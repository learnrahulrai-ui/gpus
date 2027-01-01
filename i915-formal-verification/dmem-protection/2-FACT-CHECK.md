# Fact check

Every claim can be opened and checked by hand. Line numbers: drm-xe-next `98209c0af1b6`, before my patches. `C` means `kernel/cgroup/dmem.c`, `T` means `drivers/gpu/drm/ttm/ttm_bo.c`, `P` means `mm/page_counter.c`.

Words: **VRAM** is memory on a graphics card. **Eviction**: VRAM is full, kernel throws a buffer of somebody out into normal RAM. **Asker** (kernel: evictor) needs room, **victim** (kernel: evictee) may lose a buffer. **Group** (cgroup): programs which Linux treats together, groups form a tree, its top is **root**. `dmem.min` is a hard promise that memory of a group stays, `dmem.low` a soft one. More in `1-BUG-AND-FIX.md`, section 1.

## A. Claims about kernel code

**Flaw 1, strangers**

| # | claim | where | what it says |
|---|---|---|---|
| 1 | if place to look from is root, everything may be evicted | `C:368` | `if (!parent_dmemcs(limit_pool->cs)) return true;` |
| 2 | this line is from 2024 | `git log -S'parent_dmemcs(limit_pool->cs)' -- kernel/cgroup/dmem.c` | commit b168ed458dde, which created this file |
| 3 | it could not run then: place was a group which had hit its limit, and root has no limits | `C:1015` to `:1033` | files `dmem.min`, `dmem.low`, `dmem.max` have flag `CFTYPE_NOT_ON_ROOT` |
| 4 | now caller hands in nearest common group | `T:661`, `:666` | `ancestor = dmem_cgroup_get_common_ancestor(…); limit_pool = ancestor;` |
| 5 | without a place, code below shortcut looks from root on purpose | `C:378` | "If there is no cgroup limiting memory usage, use the root cgroup instead for limit calculations." So removing shortcut gives what kernel did before |

**Flaw 2, shared verdict**

| # | claim | where | what it says |
|---|---|---|---|
| 6 | result is written into group | `P:474` to `:495` | `WRITE_ONCE(counter->emin, …)`, `WRITE_ONCE(counter->elow, …)` |
| 7 | and read back later, no lock in between | `C:387`, `:390`, `:396`, also `:786`, `:817` | `dmem_cgroup_calculate_protection(…)`, then `READ_ONCE(ctest->emin)` |
| 8 | result depends on place to look from | `P:474` | `if (parent == root)`: own setting counts directly. Otherwise share of parent's protection is added (`P:434`) |
| 9 | function warns about this use | `P:450` | "WARNING: This function is not stateless! It can only be used as part of a top-down tree iteration, not for isolated queries." |
| 10 | engineers of normal memory know this weakness | `include/linux/memcontrol.h:589` | "not robust enough to keep the protection invariant for calculated effective values for parallel reclaimers with different reclaim target" |
| 11 | old way walks through all groups which come before victim in tree | `C:319` | `css_for_each_descendant_pre(css, &limit_pool->cs->css)` |

**Flaw 3, two rulers**

| # | claim | where | what it says |
|---|---|---|---|
| 12 | asker is judged from root | `T:581`, `:584` | `dmem_cgroup_below_min(NULL, …)`, `dmem_cgroup_below_low(NULL, …)`. `NULL` means root (`C:763`: "or NULL to calculate global protection") |
| 13 | victim is judged from nearest common group | `T:661`, `:666` | see claim 4 |
| 14 | child without setting gets a share of what its parent does not hand out by name | `P:404` to `:406`, code at `:434` | "cgroups that aren't explicitly prioritized wrt each other compete freely over the allowance, but they are collectively protected from neighboring trees" |
| 15 | so share of parent is meant against neighbors, not between siblings | same place | "compete freely" among themselves, "protected from neighboring trees" |

**What was promised**

| # | claim | where | what it says |
|---|---|---|---|
| 16 | hard promise | `Documentation/admin-guide/cgroup-v2.rst:1339` | "the cgroup's memory won't be reclaimed under any conditions" |
| 17 | soft promise | same file, `:1362` | "won't be reclaimed unless there is no reclaimable memory available in unprotected cgroups" |
| 18 | same for video memory | same file, `:2990` | "The semantics are the same as for the memory cgroup controller, and are calculated in the same way." |
| 19 | TTM says it too | `T:555` to `:558` | "the 'min' limit provides a hard guarantee that memory within the cgroup's allowance will not be evicted under any circumstance" |

**Who uses it**

| # | claim | where |
|---|---|---|
| 20 | Intel xe | `drivers/gpu/drm/xe/xe_ttm_vram_mgr.c:541` |
| 21 | AMD amdgpu | `drivers/gpu/drm/amd/amdgpu/amdgpu_vram_mgr.c:970` |
| 22 | NVIDIA cards with nouveau | `drivers/gpu/drm/nouveau/nouveau_ttm.c:192` |

## B. What engineers wrote

| # | when | words | link |
|---|---|---|---|
| 23 | 15 September 2025, first version of series | "There is also memory.min and dmem.min, which prevents eviction under *any* circumstance." | [525496](https://lists.freedesktop.org/archives/dri-devel/2025-September/525496.html) |
| 24 | 25 February 2026, review | without a setting, "that watermark is zero and any BO is trivially unprotected" (BO is a buffer). True from nearest common group, not from root | [551464](https://lists.freedesktop.org/archives/dri-devel/2026-February/551464.html) |
| 25 | 11 March 2026, answer why asker may be judged from root | "the root cgroup is a guaranteed safe value […] the effective min/low protection will be capped by the protection value specified in all ancestors, which is the most conservative estimate" | [554943](https://lists.freedesktop.org/archives/dri-devel/2026-March/554943.html) |
| 26 | 4 August 2026, cover letter of merged version | "without being prone to ping-ponging (only protected allocations can evict unprotected ones, never the other way around)" | [586594](https://lists.freedesktop.org/archives/dri-devel/2026-August/586594.html) |
| 27 | 3d33e9c726d6, message of change which started all this | "If one cgroup was explicitly protected and its siblings were not, the protected cgroup should get higher priority […] This only works if we restrict the protection calculation to the subtree shared by evictor and evictee." | git |
| 28 | 18 December 2026, AMD engineer about another patch | "Always valid BOs intentionally doesn't move back to VRAM because that causes to much overhead on each CS when there is VRAM pressure." (CS is a job for GPU). So a fight for each job is just what they do not want | quoted in [629409](https://lists.freedesktop.org/archives/dri-devel/2026-December/629409.html) |

**Was it reported before?** I found no report. Searched: dri-devel from September 2025 to 23 December 2026 (series in all its versions, and every subject with dmem, cgroup or eviction), and web. Not searched: linux-mm and cgroups list in full, because their archive blocks programs. `AGENT-INSTRUCTIONS.txt` has links for a human to look.

**Known already, and not claimed as mine:** a group with `dmem.min` throws out own buffers first. Natalie Vock wrote on 4 August 2026, in an answer to Cascardo: "I'm aware of your testing showing one potential issue, which is that dmem.min protection may evict own cgroups instead of others' cgroups" ([586816](https://lists.freedesktop.org/archives/dri-devel/2026-August/586816.html)). Patch 3 leaves that as it is. An earlier version of patch 3 repaired it, but then each new buffer of a hard protected program looked at all other buffers first. On a real chip (AMD APU, 512 MB, buffers of 64 KB) that was 8 times slower: 3,178 instead of 24,640 buffers per second.

## C. Claims about programs

| # | claim | where |
|---|---|---|
| 29 | `dmemcg-booster` sets `dmem.low` to size of whole VRAM for all system groups, and in a user's session only for `app.slice` and `user@….service` | [source](https://gitlab.steamos.cloud/holo/dmemcg-booster) v0.1.3, `src/main.rs:109` to `:143` |
| 30 | foreground booster of KDE or gamescope does same for program in front | [blog of author](https://pixelcluster.github.io/VRAM-Mgmt-fixed/) |
| 31 | one click in CachyOS, packages in AUR | same blog |
| 32 | "merged upstream for Linux 7.3! Once your distro updates to Linux 7.3, all you need is the userspace utilities." | same blog |
| 33 | flaws are in released 7.3 and 7.4, not in 7.2 | `git tag --contains 3d33e9c726d6` |

## D. What was run

Kernel built from same tree as User Mode Linux: a Linux which runs as an ordinary program, with several processors and lock checking on. TTM, dmem controller, groups and processes are real.

Pretend card, all it does:

1. Tells TTM that it has 64M of VRAM. Every buffer has 1M.
2. Uses same lists of allowed places as xe and amdgpu.
3. "Moving" a buffer only changes where it is booked. Nothing is copied.

| check | as is | patch 1 | patches 1 and 2 | all three | before 3d33e9c726d6 |
|---|---|---|---|---|---|
| stranger asks, groups share only root | **16M of 48M** | 48M of 48M | 48M of 48M | 48M of 48M | 48M of 48M |
| same, but groups share a parent below root | 48M of 48M | 48M of 48M | 48M of 48M | 48M of 48M | 48M of 48M |
| kernel worker asks | **16M of 48M** | 48M of 48M | 48M of 48M | 48M of 48M | 48M of 48M |
| desktop, helper settings: system service asks | **8M of 48M** | 48M of 48M | 48M of 48M | 48M of 48M | 48M of 48M |
| same, without helper settings | 48M of 48M | 48M of 48M | 48M of 48M | 48M of 48M | 48M of 48M |
| desktop, helper settings: game and system service work, xe lists (evictions) | **400** | 0 | 0 | 0 | 0 |
| same, amdgpu lists (evictions) | **400** | 0 | 0 | 0 | 0 |
| same, without helper settings (evictions) | 0 | 0 | 0 | 0 | 0 |
| several processors, three runs (buffers lost) | **25806**, **25546**, **26222** | **12**, **1**, **13** | 0, 0, 0 | 0, 0, 0 | 0, 0, 0 |
| desktop, helper settings: two programs in background work, xe lists (evictions) | **400** | **400** | **400** | 0 | 0 |
| same, amdgpu lists (evictions) | **400** | **400** | **400** | 0 | 0 |
| same, without helper settings (evictions) | 0 | 0 | 0 | 0 | 0 |
| hard promise only for parent, one child has a soft one (evictions) | **380** | **380** | **380** | 0 | 0 |
| hard protected group needs more | **30M of 40M** | **30M of 40M** | **30M of 40M** | 40M of 40M | 40M of 40M |
| child without setting against stranger | 40M of 40M | 40M of 40M | 40M of 40M | 40M of 40M | 40M of 40M |

Patch 3 is smaller since 1 January 2027: it no longer changes row "hard protected group needs more", which stays 30M of 40M with all three (see section B). All other rows were run again with it, on released Linux 7.4, with same results.

**Bold** is wrong. "16M of 48M": protected group holds only 16M of its 48M afterwards. "Evictions": buffers thrown out while nobody asks for anything new, ten rounds of jobs. "Several processors" depends on luck: in an earlier round, patch 1 alone lost 56, 50 and 14 buffers.

| other check | result |
|---|---|
| each patch on top of previous one, built and run | yes, table above |
| TTM's own tests (KUnit) with all patches | 116 of 116 pass, also with dmem controller switched off. With smaller patch 3, on newest tree of 1 January 2027: 102 of 102 (only TTM's tests counted) |
| old against new calculation, 4 million random trees, nobody interferes | no difference |
| `checkpatch.pl --strict`, each patch | only "Missing Signed-off-by", which a human has to add |
| build with extra warnings as errors, x86 | clean |
| formal models, 13 setups (`run.sh`) | each gives expected answer |

**How long it takes to look at 60 protected buffers**, kernel without lock checking:

| | as is | all three |
|---|---|---|
| no other groups | 88 µs | 86 µs |
| 200 other groups on system | 310 µs | 84 µs |

**About lost buffers** (row "several processors"): three programs run at same time and do 20000 allocations each. Two of them live in children of one group, third one in another group, and all memory of both groups is hard protected. As is, nearly all losses come from flaw 1. With patch 1 alone only flaw 2 is left. In an earlier version of this test nothing got lost on a single processor, or when only one of them ran: somebody has to come in between.

## E. Not done

1. No run on an Intel or NVIDIA card. On a real AMD chip, all three flaws and their fixes were shown (`1-BUG-AND-FIX.md`, sections 1 and 7).
2. No measurement of frame rates. An eviction costs time, how much depends on card.
3. Never watched on a real desktop. Groups and settings are copied from source of helper tools (claim 29), programs are pretended.
