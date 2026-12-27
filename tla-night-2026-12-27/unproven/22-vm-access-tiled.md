# 22 i915 GTT mmap: debugger reads and writes linear bytes, process sees tiled bytes

Model and source only, Linux master a79543c10b20 (checked against Linux master only; drm-xe-next, drm-tip not readable here). Not run on hardware. Paths relative to drivers/gpu/drm/i915.

## Answer
- A process that maps a tiled buffer through `DRM_IOCTL_I915_GEM_MMAP_GTT` loads and stores through aperture, and a fence register rearranges each byte into tiled order (gt/intel_ggtt_fencing.c:230-231, :276). A debugger (ptrace PEEKDATA/POKEDATA, /proc/PID/mem) on same address reaches `vm_access` (gem/i915_gem_mman.c:943), which copies from backing pages at linear object offset (:521-522, :533, :540-543) and ignores tiling.
- Result: gdb shows byte of a different pixel than program sees, and a gdb write lands in a different pixel. Nothing fails; values are wrong.
- Proven by TLC: `PeekMatchesApp` and `PokeVisibleToApp` break for X and Y tiling; untiled object and fixed `vm_access` hold; process alone and debugger alone each hold.

## Terms
- GTT mmap: user mapping whose PTEs point into GPU aperture (PCI BAR) at object's GGTT address (gem/i915_gem_mman.c:463).
- fence register: register that makes CPU accesses through aperture range of 1 tiled object land at tiled positions in memory.
- backing store: object's own pages (shmem on integrated GPUs).
- `vm_access`: callback that mm core uses when a debugger touches a VM_IO/VM_PFNMAP mapping.

## What author wanted to guarantee
- mm contract (include/linux/mm.h:843-846): `access` is "called by access_process_vm when get_user_pages() fails"; generic version `generic_access_phys` is "useful for any iomem mapping", i.e. it follows PTE, so debugger sees what process sees.
- i915 chose its own: comment at gem/i915_gem_mman.c:532 "As this is primarily for debugging, let's focus on simplicity", and installs same callback on GTT and CPU mappings (:941-953). For CPU (WB/WC/UC) mappings linear backing is what process sees; for GTT mapping of tiled object it is not.
- i915's own selftest states tiled layout: writes through GTT iomap at linear offset v, then checks backing page at `tiled_offset(v)` (gem/selftests/i915_gem_mman.c:46-88, :150-162). Selftest of `vm_access` (:1442-1510) only touches offset 0 of an untiled object, where both views agree.

## Problem statement
1. Process: `DRM_IOCTL_I915_GEM_CREATE` (65536 bytes), `DRM_IOCTL_I915_GEM_SET_TILING` (`I915_TILING_Y`, stride 2048) stores tiling in `obj->tiling_and_stride` (gem/i915_gem_tiling.c:307).
2. `DRM_IOCTL_I915_GEM_MMAP_GTT` (alias of MMAP_OFFSET flags `I915_MMAP_OFFSET_GTT`, mman.c:890), then mmap: `vm_flags_set(VM_PFNMAP | ... | VM_IO)` (:1014), `vm_ops = &vm_ops_gtt` (:1061).
3. First store: `vm_fault_gtt` (:338) pins GGTT vma, `i915_vma_pin_fence` (:450) programs fence with object tiling and stride (fencing.c:230-231, :276), `remap_io_mapping` maps aperture (:463).
4. Debugger: `PTRACE_PEEKDATA` -> `__access_remote_vm` (mm/memory.c:7472): GUP refuses VM_IO/VM_PFNMAP (mm/gup.c:1302), so `vma->vm_ops->access` is called (mm/memory.c:7517-7519, under `CONFIG_HAVE_IOREMAP_PROT`, selected on x86 arch/x86/Kconfig:264).
5. `vm_access`: object offset = user offset (:521-522), `i915_gem_object_pin_map` linear map of backing pages (:533), `memcpy` at that offset (:540-543). No fence, no tiling lookup.

## Worked example
Defaults from source: Y tile on gen4+ (except 915G/GM, i915_drv.h:591) is 128 bytes x 32 rows, inside a tile row bytes go in 16-byte columns of 512 bytes (selftests/i915_gem_mman.c:298-301, :59-65); gen8+ has no bit-6 swizzle (fencing.c:582-591). Surface: NV12 luma, stride 2048 bytes, 1 tile row = 2048 x 32 = 65536 bytes. Formula for user offset with row y, byte x: backing = (y / 32) x 65536 + (y mod 32) x 16 + (x / 16) x 512 + (x mod 16).

| step | who | user offset | arithmetic | backing offset | value |
|---|---|---|---|---|---|
| 1 | process stores 7 at row 1, byte 0 | 2048 | 0 + 1 x 16 + 0 x 512 + 0 | 16 | 7 |
| 2 | process stores 9 at row 0, byte 64 | 64 | 0 + 0 + 4 x 512 + 0 | 2048 | 9 |
| 3 | process loads row 1, byte 0 | 2048 | via fence | 16 | 7 |
| 4 | gdb `x/1bx base+2048` | 2048 | `vm_access`: no translation | 2048 | 9 |
| 5 | gdb `set *(char*)(base+2048)=11` | 2048 | no translation | 2048 | 11 |
| 6 | process loads row 1, byte 0 | 2048 | via fence | 16 | 7 (not 11) |
| 7 | process loads row 0, byte 64 | 64 | via fence | 2048 | 11 (was 9) |

- gdb reports 9 where program holds 7. gdb write changes luma at row 0, column 64 from 9 to 11 and leaves row 1, column 0 at 7.
- X tiling (512 bytes x 8 rows, :303-306) same stride: user offset 2048 lives at backing 0 + 1 x 512 = 512; gdb at 2048 reads byte of user offset 8192 (row 4), since 4 x 512 = 2048.
- Untiled object: no fence (fencing.c:431-432), both views equal.

Userspace that maps tiled buffers this way: Intel media-driver (iHD VA-API, local copy 8d86c52) maps non-linear surfaces with `mos_bo_map_gtt` unless SKU `FtrUseSwSwizzling` or simulation (media_softlet/linux/common/os/mos_graphicsresource_specific_next.cpp:524-556), and that calls `DRM_IOCTL_I915_GEM_MMAP_GTT` when no local memory (media_softlet/linux/common/os/i915_production/mos_bufmgr.c:2079-2092); it sets tiling with `DRM_IOCTL_I915_GEM_SET_TILING` (:3360-3362). Mesa (crocus/i965) and xf86-video-intel not readable here (clone refused).

## What TLC says
Model `models/22-vm-access-tiled/VmAccessTiling.tla`, `run.sh`, `results.txt`, trace `trace-V_RealY_PeekAfterApp.txt`. Actors: App (fault, 2 stores, read back), Dbg (peek, poke, re-peek). App's view of offset v = backing[Tiled(v)] with `Tiled` copied from selftest `tiled_offset`.
- `PeekMatchesApp`: value debugger reads = value process would load at same address, same instant.
- `PokeVisibleToApp`: after debugger writes 11, process load at that address returns 11.

| config | meaning | result | distinct states |
|---|---|---|---|
| V_AloneApp / V_AloneAppY | process alone, X / Y | AppSelfConsistent holds | 5 / 5 |
| V_AloneDbg / V_AloneDbgY | debugger alone | DbgSelfConsistent holds | 5 / 5 |
| V_RealY_PeekAfterApp | Y, gdb after both stores | PeekMatchesApp violated | 6 |
| V_RealY_Poke | Y | PokeVisibleToApp violated | 11 |
| V_RealX_PeekAfterApp / V_RealX_Poke | X | violated | 6 / 11 |
| V_RealNone | untiled | holds | 46 |
| V_FixX / V_FixY | `vm_access` translates like fence | holds | 46 / 46 |

Ablation: removing tiling (V_RealNone) or adding translation (V_Fix*) each removes break; nothing else in path compensates.

## Already fixed or reported?
- Linux master a79543c10b20: only change to `vm_access` since 2025-06 is 95553038797 "drm/i915: consider vm_pgoff in vm_access()" (2026-11-22, series "vm_ops->access related fixes", merge 8c15fe56c78): fixes split VMAs, not tiling; its Fixes tag names original commit 9f909e215fea ("Implement vm_ops->access for gdb access into mmaps", not in local history).
- Blocked here: lore, freedesktop lists/patchwork/gitlab, drm-tip, drm-xe-next.

## Fix idea and limits
- For `I915_MMAP_TYPE_GTT` on a tiled object: read and write through aperture (pin GGTT vma mappable + fence, `io_mapping`), or translate each byte with tiling and swizzle, or refuse with -EIO instead of returning wrong bytes.
- Not proven: gen2-7 bit-6 swizzle variants (only make mismatch larger); how often developers inspect GTT-mapped tiled surfaces in gdb. Impact is debugger-only: wrong values shown, writes to wrong pixel. No effect on programs that are not traced.

## Hostile review (2026-12-27)
1. Code lines: cited above at a79543c10b20 (mman.c:338, :450, :463, :521-543, :941-953, :1014, :1061; fencing.c:230-231, :276, :431-432, :582-591; mm/memory.c:7472, :7517-7519; mm/gup.c:1302; selftests :46-88, :150-162, :298-306). drm-xe-next/drm-tip not readable.
2. Trace to code (V_RealY_PeekAfterApp):

| TLC step | action | function | file:line |
|---|---|---|---|
| 1 | Init | GEM_CREATE zeroed; SET_TILING Y stride 2048 | gem/i915_gem_tiling.c:307 |
| 2 | AFault | vm_fault_gtt, i915_vma_pin_fence, fence_update/fence_write, remap_io_mapping | mman.c:338, :450; fencing.c:230-231, :276; mman.c:463 |
| 3 | AWrite 2048<-7 | CPU store via aperture, fence detiles | backing 16 |
| 4 | AWrite 64<-9 | same | backing 2048 |
| 5 | ARead | process reads 7, 9 | - |
| 6 | DPeek | __access_remote_vm -> vm_access -> pin_map -> memcpy | mm/memory.c:7517-7519; mman.c:521-522, :533, :543 -> 9, process view 7 |

3. Ablation: fix holds (V_FixX, V_FixY); untiled holds; each actor alone holds; real X and Y break (results.txt, TLC 2026.12.27 rev 52a6ba2).
4. Trigger: GEM_CREATE, SET_TILING(I915_TILING_Y or X), MMAP_GTT, mmap, store; then PTRACE_PEEKDATA/POKEDATA or pread/pwrite on /proc/PID/mem. Platforms: integrated with aperture and fences (num_fences 32 on gen7+, fencing.c:854-858), not DG1/DG2/MTL+. Userspace: media-driver maps tiled surfaces this way (above).
5. Harm: gdb prints byte of another pixel (9 instead of 7); gdb write changes another pixel (row 0, column 64) and not intended one. Debugger-only.
6. Second read: GUP cannot take VM_PFNMAP, so `access` is only path; no lock, flag or caller translates offsets; CPU mmap types share callback correctly; git log since 2025-06 has no tiling fix. Risk: reviewer may file it under "offsets" ban; substance is that callback reads backing store while mapping shows fence view.

Verdict: SOLID mechanism (all 6 items), impact low (debugger only).
