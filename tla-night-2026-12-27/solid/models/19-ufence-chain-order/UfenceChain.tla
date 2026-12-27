---------------------------- MODULE UfenceChain ----------------------------
(* xe user fences ordered through a kernel timeline syncobj (xe_sync.c:316-331,
   commit adda4e855ab).  Model/source only, Linux a79543c10b20.
   Actors:
     Producer  : 2 ioctls (OA config, xe_oa.c:1132-1135) each add chain node n
                 for contained fence F[n] (drm_syncobj_add_point) and register
                 user_fence_cb on node n (dma_fence_add_callback -> node enable).
     Signal(f) : contained fence F[f] signals on some CPU (OA delayed work,
                 xe_oa.c:1063-1081); its callback list runs in order; each chain
                 callback queues the node's irq_work on that CPU
                 (dma-fence-chain.c:128-136).
     Irq(c)    : irq_work runner of CPU c: llist_del_all then runs items in list
                 order (kernel/irq_work.c:250-252); llist_add pushes at head, so
                 newest first.  Running a node = dma_fence_chain_irq_work:
                 enable_signaling (walk chain, add cb on first unsignalled
                 contained fence) else signal node -> user_fence_cb -> queue
                 work on xe ordered_wq (xe_sync.c:102-113).
     Writer    : xe ordered_wq, FIFO, copy_to_user(value) (xe_sync.c:78-99).
   Same user address for both fences; value of fence n is n.               *)
EXTENDS Naturals, Sequences, FiniteSets

CONSTANTS CPUS,        \* set of CPUs that may signal contained fences
          LIFO,        \* TRUE: llist push at head (real); FALSE: FIFO ablation
          CHAIN,       \* TRUE: user cb on chain node (real); FALSE: on F[n] (pre-adda4e855ab)
          INORDER,     \* TRUE: F[2] signals only after F[1] (bind-queue case)
          FIXWRITER,   \* TRUE: writer writes fence n only after n-1 written
          BATCH,       \* TRUE: several fences may signal in 1 irq-off region (hw fence irq)
          ARRAY        \* TRUE: contained fence is a dma_fence_array over 1 component
                       \*       (bind out-fence, xe_vm.c:3678-3680); array signals from
                       \*       its own irq_work (dma-fence-array.c:44-66)

N == 2
Nodes == 1..N

VARIABLES pc,        \* producer step
          csig,      \* csig[f]: component of F[f] signalled (ARRAY only)
          fsig,      \* fsig[f]: contained fence F[f] signalled
          fcb,       \* fcb[f]: sequence of nodes with chain cb on F[f]
          ucb,       \* ucb[f]: user cb registered directly on F[f] (CHAIN=FALSE)
          nsig,      \* nsig[n]: chain node n signalled
          stack,     \* stack[c]: irq_work llist of CPU c
          batch,     \* batch[c]: list taken by llist_del_all, being run
          wq,        \* ordered_wq FIFO of ufence ids
          pend,      \* FIXWRITER: set of kicked ufences not yet written
          wlog,      \* order in which values hit user memory
          mem        \* user memory value

vars == <<pc, csig, fsig, fcb, ucb, nsig, stack, batch, wq, pend, wlog, mem>>

Init == /\ pc = 1
        /\ csig = [f \in Nodes |-> FALSE]
        /\ fsig = [f \in Nodes |-> FALSE]
        /\ fcb = [f \in Nodes |-> <<>>]
        /\ ucb = [f \in Nodes |-> FALSE]
        /\ nsig = [n \in Nodes |-> FALSE]
        /\ stack = [c \in CPUS |-> <<>>]
        /\ batch = [c \in CPUS |-> <<>>]
        /\ wq = <<>>
        /\ pend = {}
        /\ wlog = <<>>
        /\ mem = 0

Push(s, n) == IF LIFO THEN <<n>> \o s ELSE Append(s, n)

\* first unsignalled contained fence walking down from node n (0 if none)
FirstUnsig(n, fs) ==
  IF \E k \in 1..n : ~fs[k]
  THEN CHOOSE k \in 1..n : ~fs[k] /\ \A j \in (k+1)..n : fs[j]
  ELSE 0

Kick(n) == IF FIXWRITER THEN /\ pend' = pend \cup {n} /\ UNCHANGED wq
                        ELSE /\ wq' = Append(wq, n) /\ UNCHANGED pend

\* push callbacks cbs (sequence) onto list s in order
PushAll(s, cbs) == LET RECURSIVE P(_, _)
                       P(t, i) == IF i > Len(cbs) THEN t ELSE P(Push(t, cbs[i]), i + 1)
                   IN P(s, 1)

\* CPU c is back in normal context only after its irq_work list ran empty
Drained(c) == stack[c] = <<>> /\ batch[c] = <<>>

\* Producer: ioctl n = add node n, register user cb (node enable_signaling)
Produce(cpu) ==
  /\ pc \in Nodes
  /\ Drained(cpu)      \* ioctl runs in process context on cpu
  /\ LET n == pc IN
     IF CHAIN THEN
       LET k == FirstUnsig(n, fsig) IN
       IF k = 0
       THEN /\ nsig' = [nsig EXCEPT ![n] = TRUE]   \* -ENOENT -> kick at once
            /\ Kick(n) /\ UNCHANGED fcb
       ELSE /\ fcb' = [fcb EXCEPT ![k] = Append(@, n)]
            /\ UNCHANGED <<nsig, wq, pend>>
     ELSE
       IF fsig[n] THEN Kick(n) /\ UNCHANGED <<fcb, nsig>>
       ELSE /\ UNCHANGED <<fcb, nsig, wq, pend>>
  /\ ucb' = IF CHAIN THEN ucb ELSE [ucb EXCEPT ![pc] = ~fsig[pc]]
  /\ pc' = pc + 1
  /\ UNCHANGED <<csig, fsig, stack, batch, wlog, mem>>

\* fences in set S signal on CPU c inside 1 irq-off region, lowest index first.
\* Without ARRAY each F[f] signals: chain cbs queue node irq_work.
\* With ARRAY the component signals: array cb queues the array irq_work.
Signal(S, c) ==
  /\ S # {} /\ (~BATCH => Cardinality(S) = 1)
  /\ Drained(c)
  /\ \A f \in S : ~csig[f] /\ ~fsig[f] /\ pc > f   \* F[f] exists after ioctl f
  /\ (INORDER => \A f \in S : \A g \in 1..(f-1) : csig[g] \/ fsig[g] \/ g \in S)
  /\ LET L == CHOOSE q \in [1..Cardinality(S) -> S] :
                 \A i, j \in 1..Cardinality(S) : i < j => q[i] < q[j]
         Items == IF ARRAY
                  THEN [i \in 1..Len(L) |-> <<"A", L[i]>>]
                  ELSE LET RECURSIVE C(_)
                           C(i) == IF i > Len(L) THEN <<>>
                                   ELSE [k \in 1..Len(fcb[L[i]]) |-> <<"N", fcb[L[i]][k]>>] \o C(i + 1)
                       IN C(1)
     IN /\ stack' = [stack EXCEPT ![c] = PushAll(@, Items)]
        /\ IF ARRAY
           THEN /\ csig' = [f \in Nodes |-> csig[f] \/ f \in S]
                /\ UNCHANGED <<fsig, fcb, ucb, wq, pend>>
           ELSE /\ fsig' = [f \in Nodes |-> fsig[f] \/ f \in S]
                /\ fcb' = [f \in Nodes |-> IF f \in S THEN <<>> ELSE fcb[f]]
                /\ ucb' = [f \in Nodes |-> IF f \in S THEN FALSE ELSE ucb[f]]
                /\ LET K == {f \in S : ~CHAIN /\ ucb[f]} IN
                     IF K = {} THEN UNCHANGED <<wq, pend>>
                     ELSE IF FIXWRITER THEN /\ pend' = pend \cup K /\ UNCHANGED wq
                     ELSE /\ wq' = wq \o [i \in 1..Cardinality(K) |->
                                 CHOOSE x \in K : Cardinality({y \in K : y < x}) = i - 1]
                          /\ UNCHANGED pend
                /\ UNCHANGED csig
  /\ UNCHANGED <<pc, nsig, batch, wlog, mem>>

\* irq_work_run_list: llist_del_all
Take(c) ==
  /\ batch[c] = <<>> /\ stack[c] # <<>>
  /\ batch' = [batch EXCEPT ![c] = stack[c]]
  /\ stack' = [stack EXCEPT ![c] = <<>>]
  /\ UNCHANGED <<pc, csig, fsig, fcb, ucb, nsig, wq, pend, wlog, mem>>

\* irq_work item at head of batch: array signals (runs its cbs, pushing node
\* work on same CPU), or dma_fence_chain_irq_work for a node
RunOne(c) ==
  /\ batch[c] # <<>>
  /\ LET it == Head(batch[c]) IN
     IF it[1] = "A"
     THEN LET f == it[2] IN
          /\ fsig' = [fsig EXCEPT ![f] = TRUE]
          /\ fcb' = [fcb EXCEPT ![f] = <<>>]
          /\ stack' = [stack EXCEPT ![c] =
                PushAll(@, [k \in 1..Len(fcb[f]) |-> <<"N", fcb[f][k]>>])]
          /\ ucb' = [ucb EXCEPT ![f] = FALSE]
          /\ IF ~CHAIN /\ ucb[f] THEN Kick(f) ELSE UNCHANGED <<wq, pend>>
          /\ UNCHANGED nsig
     ELSE LET n == it[2] IN
          LET k == FirstUnsig(n, fsig) IN
          /\ IF k = 0
             THEN /\ nsig' = [nsig EXCEPT ![n] = TRUE]
                  /\ Kick(n) /\ UNCHANGED fcb
             ELSE /\ fcb' = [fcb EXCEPT ![k] = Append(@, n)]
                  /\ UNCHANGED <<nsig, wq, pend>>
          /\ UNCHANGED <<fsig, stack, ucb>>
  /\ batch' = [batch EXCEPT ![c] = Tail(@)]
  /\ UNCHANGED <<pc, csig, wlog, mem>>

Write ==
  IF FIXWRITER
  THEN /\ \E n \in pend : n = Len(wlog) + 1
       /\ LET n == Len(wlog) + 1 IN
            /\ pend' = pend \ {n}
            /\ wlog' = Append(wlog, n)
            /\ mem' = n
       /\ UNCHANGED <<pc, csig, fsig, fcb, ucb, nsig, stack, batch, wq>>
  ELSE /\ wq # <<>>
       /\ wlog' = Append(wlog, Head(wq))
       /\ mem' = Head(wq)
       /\ wq' = Tail(wq)
       /\ UNCHANGED <<pc, csig, fsig, fcb, ucb, nsig, stack, batch, pend>>

Done == /\ Len(wlog) = N /\ UNCHANGED vars

Next == \/ \E cpu \in CPUS : Produce(cpu)
        \/ \E S \in SUBSET Nodes, c \in CPUS : Signal(S, c)
        \/ \E c \in CPUS : Take(c) \/ RunOne(c)
        \/ Write
        \/ Done

Spec == Init /\ [][Next]_vars /\ WF_vars(Next)

\* Promise of adda4e855ab: user fence writebacks occur in point order
WriteOrder == \A i \in 1..Len(wlog) : wlog[i] = i
\* After both writes, memory holds the newer value
FinalValue == Len(wlog) = N => mem = N
\* chain node of later point never marked signalled before earlier one
NodeOrder == \A n \in Nodes : nsig[n] => \A m \in 1..n : nsig[m]
TypeOK == /\ pc \in 1..(N+1) /\ mem \in 0..N
=============================================================================
