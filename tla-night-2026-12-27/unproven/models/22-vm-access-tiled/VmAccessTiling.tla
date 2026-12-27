--------------------------- MODULE VmAccessTiling ---------------------------
(* i915 GTT mmap of 1 tiled object vs ptrace / /proc/PID/mem access.      *)
(* Source: Linux master a79543c10b20, drivers/gpu/drm/i915.                 *)
(* Actors, each its own process:                                            *)
(*   App   user thread: loads/stores through GTT mmap; first access runs    *)
(*         vm_fault_gtt (gem/i915_gem_mman.c:327-500), which programs fence *)
(*         register (i915_vma_pin_fence :449) and maps aperture (:462).     *)
(*         Aperture byte at linear offset v lands in backing byte           *)
(*         Tiled(v) (selftests/i915_gem_mman.c:44-88 tiled_offset, X tile  *)
(*         512 B x 8 rows :303-306, no bit-6 swizzle on gen8+              *)
(*         gt/intel_ggtt_fencing.c:582-591).                                *)
(*   Dbg   debugger: PTRACE_PEEKDATA/POKEDATA -> __access_remote_vm         *)
(*         (mm/memory.c:7512-7519) -> vm_ops_gtt.access = vm_access         *)
(*         (gem/i915_gem_mman.c:503-554): object offset = user offset,      *)
(*         memcpy on i915_gem_object_pin_map (linear backing).             *)
EXTENDS Naturals, Sequences, TLC

CONSTANTS Tiling,    \* tiling set by DRM_IOCTL_I915_GEM_SET_TILING before mmap: "X", "Y" or "NONE"
          Stride,    \* bytes per row, e.g. 2048
          AppOn, DbgOn,
          DbgWaits,  \* debugger attaches after App finished (gdb breakpoint after both stores)
          Fix        \* vm_access translates offset like fence does for GTT mmo

(* selftests/i915_gem_mman.c:46-88; X: :52-58 with width 512, height 8, size 12;
   Y (128-byte, gen4+ except 945): :59-65 with height 32, span 16, 512 *)
Tiled(v) == LET y  == v \div Stride
                x  == v % Stride
            IN CASE Tiling = "X" -> (y \div 8) * Stride * 8 + (y % 8) * 512 + (x \div 512) * 4096 + (x % 512)
                 [] Tiling = "Y" -> (y \div 32) * Stride * 32 + (y % 32) * 16 + (x \div 16) * 512 + (x % 16)
                 [] OTHER -> v

(* App writes byte row 1 col 0, then the byte whose tiled home is backing 2048;
   debugger looks at row 1 col 0 (user offset 2048) *)
AppWrites == IF Tiling = "Y" THEN << <<2048, 7>>, <<64, 9>> >>
             ELSE << <<2048, 7>>, <<8192, 9>> >>
DbgAddr   == 2048
DbgPoke   == 11
Offs == {0, 16, 64, 512, 2048, 4096, 8192} \cup {Tiled(2048), Tiled(8192), Tiled(64)}

VARIABLES wi,       \* index of next App write
          mem,      \* backing store bytes (shmem pages), offset -> value
          fence,    \* fence register programmed for V: "none" or "X"
          pte,      \* CPU PTEs of GTT mmap present
          apc, dpc,
          appSeen,  \* values App read back
          dbgSeen,  \* value Dbg peeked
          poked,    \* Dbg has poked
          appAt     \* App's view of DbgAddr taken in same step as Dbg's access

vars == <<wi, mem, fence, pte, apc, dpc, appSeen, dbgSeen, poked, appAt>>

GttPhys(v) == IF fence # "none" THEN Tiled(v) ELSE v          \* what a CPU load through aperture hits
AccPhys(v) == IF Fix THEN Tiled(v) ELSE v                   \* vm_access: addr used directly :513-515, :529-535
AppView(v) == mem[Tiled(v)]     \* what App's load at v returns (fault programs fence first)

Init == /\ wi = 1
        /\ mem = [o \in Offs |-> 0]          \* GEM_CREATE: zeroed shmem pages
        /\ fence = "none" /\ pte = FALSE
        /\ apc = IF AppOn THEN "fault" ELSE "done"
        /\ dpc = IF DbgOn THEN "peek" ELSE "done"
        /\ appSeen = <<>> /\ dbgSeen = 0 /\ poked = FALSE /\ appAt = 0

(* ---- App ---- *)
AFault == /\ apc = "fault"                     \* first touch: vm_fault_gtt
          /\ fence' = IF Tiling # "NONE" THEN Tiling ELSE "none"
          /\ pte' = TRUE /\ apc' = "write"
          /\ UNCHANGED <<wi, mem, dpc, appSeen, dbgSeen, poked, appAt>>
AWrite == /\ apc = "write" /\ pte
          /\ mem' = [mem EXCEPT ![GttPhys(AppWrites[wi][1])] = AppWrites[wi][2]]
          /\ apc' = IF wi = Len(AppWrites) THEN "read" ELSE "write"
          /\ wi' = IF wi = Len(AppWrites) THEN wi ELSE wi + 1
          /\ UNCHANGED <<fence, pte, dpc, appSeen, dbgSeen, poked, appAt>>
ARead == /\ apc = "read" /\ pte
         /\ appSeen' = [i \in 1..Len(AppWrites) |-> mem[GttPhys(AppWrites[i][1])]]
         /\ apc' = "done"
         /\ UNCHANGED <<wi, mem, fence, pte, dpc, dbgSeen, poked, appAt>>
App == AFault \/ AWrite \/ ARead

(* ---- Dbg ---- *)
DPeek == /\ dpc = "peek" /\ (DbgWaits => apc = "done")
         /\ dbgSeen' = mem[AccPhys(DbgAddr)]
         /\ appAt' = AppView(DbgAddr)
         /\ dpc' = "check"
         /\ UNCHANGED <<wi, mem, fence, pte, apc, appSeen, poked>>
DCheck == /\ dpc = "check"                     \* snapshot for invariant, then poke
          /\ dpc' = "poke"
          /\ UNCHANGED <<wi, mem, fence, pte, apc, appSeen, dbgSeen, poked, appAt>>
DPoke == /\ dpc = "poke"
         /\ mem' = [mem EXCEPT ![AccPhys(DbgAddr)] = DbgPoke]
         /\ poked' = TRUE /\ dpc' = "repeek"
         /\ appAt' = LET m2 == [mem EXCEPT ![AccPhys(DbgAddr)] = DbgPoke]
                     IN m2[Tiled(DbgAddr)]
         /\ UNCHANGED <<wi, fence, pte, apc, appSeen, dbgSeen>>
DRepeek == /\ dpc = "repeek"
           /\ dbgSeen' = mem[AccPhys(DbgAddr)]
           /\ dpc' = "done"
           /\ UNCHANGED <<wi, mem, fence, pte, apc, appSeen, poked, appAt>>
Dbg == DPeek \/ DCheck \/ DPoke \/ DRepeek

Done == apc = "done" /\ dpc = "done" /\ UNCHANGED vars
Next == App \/ Dbg \/ Done
Spec == Init /\ [][Next]_vars

(* Each actor alone *)
AppSelfConsistent == (apc = "done" /\ AppOn /\ ~poked) =>
                     \A i \in 1..Len(AppWrites) : appSeen[i] = AppWrites[i][2]
DbgSelfConsistent == (dpc = "done" /\ DbgOn) => dbgSeen = DbgPoke
(* Shared promise: debugger sees and changes what process sees at same address *)
PeekMatchesApp == (dpc = "check") => dbgSeen = appAt
PokeVisibleToApp == (dpc = "repeek") => appAt = DbgPoke
Shared == PeekMatchesApp /\ PokeVisibleToApp
=============================================================================
