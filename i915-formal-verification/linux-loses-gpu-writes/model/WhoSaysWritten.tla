--------------------------- MODULE WhoSaysWritten ---------------------------
(* One page of memory. A CPU and a device (GPU) write to it, Linux may need *)
(* its RAM at any time. Who tells Linux that the page was written?          *)
(*                                                                          *)
(* Linux (reclaim): "A clean page holds nothing new, so I can drop it."     *)
(* HMM:             "The CPU may write this page, so the device may, too."  *)
(* Each sentence is right alone. Together they lose data.                   *)
EXTENDS Naturals
CONSTANTS Repair,   \* "none", "hmm": only a dirty page is writable for a device, "driver": driver marks it, as RDMA does
          Kind,     \* "shared", "normal" or "freed" (MADV_FREE is possible)
          Max       \* how many writes
VARIABLES ram,      \* data in RAM, or 0 if the page is not in RAM
          store,    \* what Linux can bring back: swap, or zeros
          pte,      \* entry in the CPU's page table: "none", "clean" (may write, but did not), "dirty"
          marked,   \* dirty mark at the page itself
          dev,      \* what the device may do: "none", "read", "write"
          last      \* newest data somebody has written
vars == <<ram, store, pte, marked, dev, last>>

InRam == pte # "none"
Init == ram = 0 /\ store = 0 /\ pte = "none" /\ marked = FALSE /\ dev = "none" /\ last = 0

Load == IF InRam THEN ram ELSE store
\* A CPU reads: the page comes back. Its entry allows writing already, as for shared memory and after swap-in.
CpuRead == ~InRam /\ ram' = store /\ pte' = "clean" /\ marked' = FALSE /\ UNCHANGED <<store, dev, last>>
\* A CPU writes: the processor itself sets the dirty bit.
CpuWrite == last < Max /\ last' = last + 1 /\ ram' = last + 1 /\ pte' = "dirty"
            /\ marked' = (InRam /\ marked) /\ UNCHANGED <<store, dev>>
\* The device wants to write: HMM looks at the entry. If it is not good enough, HMM does what a CPU write would do.
GoodEnough == IF Repair = "hmm" THEN pte = "dirty" ELSE pte \in {"clean", "dirty"}
DeviceMap == dev # "write" /\ dev' = "write" /\ ram' = Load /\ pte' = (IF GoodEnough THEN pte ELSE "dirty")
             /\ marked' = (InRam /\ marked) /\ UNCHANGED <<store, last>>
\* The device writes: nobody sets a dirty bit.
DeviceWrite == dev = "write" /\ last < Max /\ last' = last + 1 /\ ram' = last + 1 /\ UNCHANGED <<store, pte, marked, dev>>
\* Every change of the entry tells the driver first: it takes the page away from the device. RDMA's driver also marks it.
Told == marked \/ (Repair = "driver" /\ dev = "write")
\* MADV_FREE: "drop it if you like, unless somebody writes again". Linux sets the entry to clean. Data may be lost until then.
Free == Kind = "freed" /\ InRam /\ pte' = "clean" /\ marked' = FALSE /\ dev' = "none"
        /\ ram' = 0 /\ store' = 0 /\ last' = 0
\* RAM is tight: Linux saves a dirty page and drops a clean one.
Reclaim == InRam /\ dev' = "none" /\ pte' = "none" /\ marked' = FALSE /\ ram' = 0
           /\ store' = (IF pte = "dirty" \/ Told THEN ram ELSE store) /\ UNCHANGED last
Next == CpuRead \/ CpuWrite \/ DeviceMap \/ DeviceWrite \/ Free \/ Reclaim
Spec == Init /\ [][Next]_vars

NothingLost == Load = last
=============================================================================
