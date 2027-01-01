----------------------------- MODULE ForkAndGpu -----------------------------
(* A program has 1 page. It forks: its copy must keep the old data. Linux    *)
(* lets both share the page until somebody writes. Then the writer must get  *)
(* an own copy. Does a GPU of the original follow this rule?                 *)
(*                                                                           *)
(* HMM:    "This page is in your own video memory. I only tell you where."   *)
(* Driver: "I asked for write access and got no error. So I may write."      *)
EXTENDS Naturals
CONSTANTS Driver,   \* "trusts": takes no error as permission (drm_gpusvm, amdkfd), "checks": looks at the write flag
          Max
VARIABLES frame,    \* frame[x]: which piece of memory program x uses, 1 or 2
          data,     \* data[f]: what is in it
          writable, \* may program x write without a copy?
          vram,     \* is the memory of the original in video memory?
          gpu,      \* may the GPU of the original write, and to which piece? 0: not mapped
          forked, want
vars == <<frame, data, writable, vram, gpu, forked, want>>
X == {"original", "copy"}
Init == /\ frame = [x \in X |-> 1] /\ data = [f \in {1, 2} |-> 0] /\ writable = [x \in X |-> TRUE]
        /\ vram \in BOOLEAN /\ gpu = 0 /\ forked = FALSE /\ want = [x \in X |-> 0]
Shared == forked /\ frame["original"] = frame["copy"]
\* fork(): nobody may write directly any more, and the GPU loses its access
Fork == /\ ~forked /\ forked' = TRUE /\ writable' = [x \in X |-> FALSE] /\ gpu' = 0
        /\ want' = [want EXCEPT !["copy"] = want["original"]] /\ UNCHANGED <<frame, data, vram>>
\* what a write fault does: the writer gets an own piece if it is still shared
After(x) == IF Shared /\ ~writable[x] THEN 2 ELSE frame[x]
CpuWrite(x) == /\ (x = "original" \/ forked) /\ want[x] < Max
               /\ LET f == After(x) IN /\ frame' = [frame EXCEPT ![x] = f] /\ data' = [data EXCEPT ![f] = want[x] + 1]
               /\ writable' = [writable EXCEPT ![x] = TRUE] /\ want' = [want EXCEPT ![x] = @ + 1]
               /\ vram' = FALSE /\ gpu' = 0 /\ UNCHANGED forked
\* the GPU of the original wants to write. In RAM, HMM makes a write fault. In video memory it does not
Faults == ~vram \/ (Driver = "checks" /\ ~writable["original"])
GpuMap == /\ gpu = 0
          /\ IF Faults
             THEN LET f == After("original") IN /\ frame' = [frame EXCEPT !["original"] = f]
                  /\ data' = [data EXCEPT ![f] = data[frame["original"]]] /\ writable' = [writable EXCEPT !["original"] = TRUE]
                  /\ vram' = FALSE /\ gpu' = f
             ELSE gpu' = frame["original"] /\ UNCHANGED <<frame, data, writable, vram>>
          /\ UNCHANGED <<forked, want>>
GpuWrite == /\ gpu # 0 /\ want["original"] < Max /\ data' = [data EXCEPT ![gpu] = want["original"] + 1]
            /\ want' = [want EXCEPT !["original"] = @ + 1] /\ UNCHANGED <<frame, writable, vram, gpu, forked>>
\* Linux or the driver may move the page at any time
Move == vram' = ~vram /\ gpu' = 0 /\ UNCHANGED <<frame, data, writable, forked, want>>
Next == Fork \/ (\E x \in X : CpuWrite(x)) \/ GpuMap \/ GpuWrite \/ Move
Spec == Init /\ [][Next]_vars
EachKeepsItsOwnData == data[frame["original"]] = want["original"] /\ (forked => data[frame["copy"]] = want["copy"])
=============================================================================
