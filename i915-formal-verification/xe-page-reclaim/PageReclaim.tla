---------------------------- MODULE PageReclaim ----------------------------
(***************************************************************************)
(* How xe decides what to push out of GPU cache when memory is unmapped.   *)
(* Follows drivers/gpu/drm/xe at drm-xe-next 98209c0af1b6. No bug is       *)
(* written in; every action copies one piece of C:                         *)
(*                                                                         *)
(*   VM_BIND ioctl, planning part                    Request               *)
(*     xe_pt_stage_unbind_entry(), add_pte_to_prl()    ListFor             *)
(*   bind job runs, then TLB invalidation with list  RunOldest             *)
(*   GPU job writes through the address              GpuWrite              *)
(*   application drops its handle                    Close                 *)
(*   last user is gone, pages go back to system      GiveBack              *)
(*                                                                         *)
(* One address is enough. An application may ask for the next map or unmap *)
(* while earlier ones still wait for something, so requests form a queue.  *)
(*                                                                         *)
(* GUARD = "empty"    driver as is: if page table entry reads as empty,    *)
(*                    flush whole cache instead of using a list            *)
(* GUARD = "pending"  fix: also flush whole cache if an earlier request    *)
(*                    for this address did not run yet                     *)
(***************************************************************************)
EXTENDS Naturals, Sequences, FiniteSets

CONSTANTS Bufs,          \* buffers of the application
          Requests,      \* how many maps and unmaps are asked for
          QueueMax,      \* how many of them may wait at a time
          Placeholders,  \* TRUE: NULL mappings are used too (Vulkan sparse)
          Scratch,       \* TRUE: VM has scratch pages, so an address with
                         \*       nothing mapped does not read as empty
          OwnMapping,    \* TRUE: every buffer has another, permanent mapping
                         \*       which goes away with the buffer (Mesa's anv)
          GUARD

Nothing == "nothing"          \* nothing mapped
Placeholder == "placeholder"  \* NULL mapping
Empty == "empty"              \* page table entry is zero
Page0 == "page 0"             \* entry points to no memory, address bits zero
WholeCache == {"whole cache"}

Targets == Bufs \cup {Nothing} \cup (IF Placeholders THEN {Placeholder} ELSE {})

VARIABLES
  entry,    \* what page table memory holds right now
  plan,     \* what driver believes is mapped after all requests ran
  queue,    \* requests which are planned but did not run
  asked,    \* number of requests so far
  unsaved,  \* buffers with data in GPU cache which RAM does not have yet
  open,     \* buffers the application still holds
  given     \* buffers whose pages were given back to the system

vars == <<entry, plan, queue, asked, unsaved, open, given>>

(* What a finished request leaves in page table memory *)
EntryOf(t) == CASE t = Nothing     -> IF Scratch THEN Page0 ELSE Empty
                [] t = Placeholder -> Page0
                [] OTHER           -> t

Init ==
  /\ entry = EntryOf(Nothing) /\ plan = Nothing
  /\ queue = <<>> /\ asked = 0
  /\ unsaved = {} /\ open = Bufs /\ given = {}

(* List of pages to flush, made while request is planned. It is made from  *)
(* page table memory as it is now.                                         *)
ListFor(old) ==
  IF old \notin Bufs THEN {}                       \* xe_page_reclaim_skip()
  ELSE IF GUARD = "pending" /\ queue # <<>> THEN WholeCache
  ELSE IF entry = Empty THEN WholeCache            \* if (!pte) abort
  ELSE {entry}

Request(t) ==
  /\ asked < Requests /\ Len(queue) < QueueMax
  /\ t # plan /\ (t \in Bufs => t \in open)
  /\ queue' = Append(queue, [new |-> t, old |-> plan, list |-> ListFor(plan),
                             late |-> queue # <<>>])
  /\ plan' = t /\ asked' = asked + 1
  /\ UNCHANGED <<entry, unsaved, open, given>>

(* Bind queue is in order. New entry is written, then firmware flushes     *)
(* what the list says, then request is reported as done.                   *)
RunOldest ==
  /\ queue # <<>>
  /\ LET r == Head(queue) IN
     /\ entry' = EntryOf(r.new)
     /\ unsaved' = IF r.list = WholeCache THEN {} ELSE unsaved \ r.list
  /\ queue' = Tail(queue)
  /\ UNCHANGED <<plan, asked, open, given>>

GpuWrite ==
  /\ entry \in Bufs
  /\ unsaved' = unsaved \cup {entry}
  /\ UNCHANGED <<entry, plan, queue, asked, open, given>>

Close(b) ==
  /\ b \in open /\ open' = open \ {b}
  /\ UNCHANGED <<entry, plan, queue, asked, unsaved, given>>

(* A mapping holds a reference to its buffer until its unmap has run *)
InUse(b) == \/ b \in open \/ b = plan \/ b = entry
            \/ \E i \in 1..Len(queue) : b \in {queue[i].new, queue[i].old}

GiveBack(b) ==
  /\ b \notin given /\ ~InUse(b)
  /\ given' = given \cup {b}
  /\ unsaved' = IF OwnMapping THEN unsaved \ {b} ELSE unsaved
  /\ UNCHANGED <<entry, plan, queue, asked, open>>

Next == \/ \E t \in Targets : Request(t)
        \/ RunOldest \/ GpuWrite
        \/ \E b \in Bufs : Close(b) \/ GiveBack(b)

Spec == Init /\ [][Next]_vars

-----------------------------------------------------------------------------
TypeOK ==
  /\ entry \in Bufs \cup {Empty, Page0} /\ plan \in Targets
  /\ asked \in 0..Requests /\ Len(queue) <= QueueMax
  /\ unsaved \subseteq Bufs /\ open \subseteq Bufs /\ given \subseteq Bufs

(* xe_device_is_l2_flush_optimized(): "we now need to somehow flush non-XA *)
(* before freeing system memory pages, otherwise dirty cachelines could be *)
(* flushed after the free"                                                 *)
SavedBeforeGivenBack == given \cap unsaved = {}

(* Written belief behind the guard: an entry which is not written yet can  *)
(* be recognised because it is empty. So a list always names the buffer    *)
(* which is unmapped.                                                      *)
ListNamesUnmappedBuffer ==
  \A i \in 1..Len(queue) :
    LET r == queue[i] IN
    r.old \in Bufs /\ r.list # WholeCache => r.old \in r.list

(* Fix must not throw the feature away: whole cache is flushed only if     *)
(* something was still waiting when request was planned                    *)
ListIsUsedWhenNothingWaits ==
  \A i \in 1..Len(queue) : queue[i].list = WholeCache => queue[i].late
=============================================================================
