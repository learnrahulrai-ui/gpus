# Driver loses track of its own GPU page tables: six bugs, six fixes

Real bugs in Intel's xe driver, in sequences which its interface allows. Nothing has to fail for them: no error, no crash, no unlucky timing.
Worst of them: a program gives a hint about a **part** of a buffer. Later that buffer is moved away because memory is short, and GPU goes on writing into its old pages, which belong to somebody else by then.

Tree used: drm-xe-next `98209c0af1b6`, 2026-12-21. Not run on a real GPU. See section 8 for what was run.

## 1. Words, from zero

| word | meaning |
|---|---|
| buffer | piece of memory which a program lets GPU use |
| mapping | program picks a GPU address for a buffer (`VM_BIND` ioctl). Driver keeps a record of it, called VMA |
| page table | table in memory. For each GPU address it says which page of memory is behind it. A line in it is an entry |
| TLB | GPU's own store of entries which it used before. GPU looks there first. When driver changes an entry, it has to tell GPU to forget its copy |
| flush | telling GPU to forget |
| page fault | GPU meets an empty entry and asks driver to fill it. Works only in address spaces which were created for it ("fault mode"). In all others, a GPU job which meets an empty entry fails |
| hint | `MADVISE` ioctl. Program says how it will use an address range: atomic operations from CPU and GPU, another cache setting (PAT), and so on. Entries depend on that, so they have to be written again |
| eviction | memory is short. Driver saves a buffer elsewhere, and its pages go to somebody else |
| sparse mapping | address range with nothing behind it, on purpose. Reads give zero, writes vanish (NULL mapping) |
| scratch pages | option of an address space: every address where nothing is mapped gets a filler entry. Reads give zero, writes vanish, and **no page fault happens** |
| mirror | CPU address mirror, shared virtual memory (SVM). GPU uses same addresses as program does. Page faults fill entries on demand |

## 2. What driver writes down, and why

Reading page tables is slow, they can live in video memory. So for each mapping driver keeps two marks:

- `tile_present`: entries **were written**
- `tile_invalidated`: entries **were erased again**

From then on it decides by these marks alone. It never looks into page tables to see what is really there.

That is fine as long as marks are true, and as long as every place in driver reads them in same way. Below are six places where that is not so.

| patch | what an engineer believed | what follows |
|---|---|---|
| 1 | "marked as erased" means that GPU has forgotten too | GPU writes into memory of somebody else |
| 2 | after a hint, somebody will write entries again | next GPU job finds no memory |
| 3 | leftover of a cut mapping is in same state as before | page faults without end |
| 4 | a mapping without a buffer is a mirror, and has no entries of its own | a buffer which GPU can never reach |
| 5 | whoever maps something removes filler entries first | shared memory reads zeros and loses every write |
| 6 | guessing a very big page size makes this mistake impossible | a mapping which never gets entries |

## 3. Patch 1: hint on a part, damage in memory of somebody else

What they do when a hint arrives (`xe_vm_madvise.c`): erase entries of each mapping which hint touches, mark it as erased, flush.

A mapping with a buffer is never cut by a hint. So entries of **whole** mapping are erased, and whole mapping gets that mark. But flush covers only **range of hint**.

| step | what happens | page table | GPU's TLB | mark "erased" |
|---|---|---|---|---|
| 1 | program maps a buffer, GPU uses all of it | pages of buffer | pages of buffer | no |
| 2 | program gives a hint for first quarter | all erased | first quarter forgotten, **rest still there** | yes, for all |
| 3 | memory is short. Driver takes pages away. It sees mark "erased", so it has nothing to erase, **and skips flush too** | erased | **rest still there** | yes |
| 4 | those pages get a new owner | erased | **rest still there** | yes |
| 5 | GPU writes to rest of buffer | erased | used, no page fault | yes |

Step 5 lands in memory of new owner. And program never sees what its GPU has written.

Step 3 is where belief sits. `xe_vm_invalidate_vma_submit()` flushes only what it has just erased. For that to be right, "erased" must always include "GPU has forgotten".

**How it was born.** First versions of hint code did not set this mark for buffers at all. Review of 30 May 2025: "Additionally, you don't set vma->tile_invalidated here — you'll need to do that." True: without it, a page fault finds "entries are there" and does nothing. Next version sets it. But same mark also tells eviction that GPU has forgotten, and flush stayed as it was. So one mark got two meanings: "entries are erased" for page faults, "entries are erased and GPU has forgotten" for eviction.

Fix: flush everything which was erased, not only range of hint.

## 4. Patch 2: hint, then next job finds nothing

Erasing entries is fine in fault mode: GPU faults, driver writes them again.

Most address spaces have no page faults. There, entries must be written again **before** next job starts, and driver keeps lists of mappings which need that. Eviction puts mappings on such a list. Hint does not.

| step | what happens | page table |
|---|---|---|
| 1 | program maps a buffer, runs a job | pages of buffer |
| 2 | program gives a hint about atomic operations or cache setting | erased, on no list |
| 3 | program runs next job. Driver looks at its lists: nothing to do | **empty** |

**How it was born.** Cover letter of first version says how hints were meant to work: "invalidate existing PTEs so that the next page fault/prefetch can use the new attributes". So a page fault was part of plan, and first versions refused address spaces without page faults. Review of 14 May 2025: "Do we want to restrict this fault mode? Maybe check with Mesa if they see any use cases." Next version dropped that check ("xe_vm_in_fault_mode can't be enabled by Mesa, hence allow ioctl in non fault mode too"). I found no mail which asks who writes entries again when there is no page fault.

Hints which only say "this buffer may be thrown away" (purgeable) are not affected, they erase nothing.

Fix: put erased mappings on that list, as eviction does.

## 5. Patch 3: leftover forgets that it is empty

Program unmaps a part of a mapping. What stays becomes a new mapping, with a new record. If cut fits to size of entries, entries can stay as they are, and driver only copies mark "written" to new record.

Mark "erased" is not copied.

| step | what happens | page table | marks |
|---|---|---|---|
| 1 | program maps a buffer in fault mode, GPU uses it | pages of buffer | written |
| 2 | eviction, or a hint | erased | written, erased |
| 3 | program unmaps a part | leftover: erased | leftover: written. **"Erased" is lost** |
| 4 | GPU uses leftover, page fault | erased | driver reads marks: entries are there, nothing to do, go on |
| 5 | GPU goes on, meets same empty entry | erased | step 4 again, without end |

Commit which copies "written" says why (81d11b9d6625): "tile_present mask needs to be updated for the newly created vma to properly reflect the state of the vma". That is half of its state.

Fix: copy "erased" too, while buffer is locked, so that an eviction at same moment cannot get lost.

## 6. Patch 4 and 5: when a filler entry silences GPU

A page fault is GPU's only way to say "something is missing here". An entry which answers with zeros takes that away. Both patches are about such entries which stay where they should not.

**Patch 4, sparse mapping.** Hint on a part of a mapping **without** a buffer cuts it, so that each part can have its own setting. This was made for mirrors: a mirror has no entries of its own, so cutting only touches records. A sparse mapping has no buffer either, but it does have entries.

| step | what happens | page table |
|---|---|---|
| 1 | program makes a sparse mapping in fault mode, GPU reads it | sparse entries |
| 2 | hint on a part. That part gets a new record **without** mark "written" | sparse entries |
| 3 | program unmaps all of it. Driver removes entries only where mark says "written" | that part keeps **sparse entries** |
| 4 | program maps a buffer there | **sparse entries** |
| 5 | GPU uses buffer. An entry is there, so no page fault | reads zeros, writes vanish |

**How it was born.** Review of 29 July 2025: "you can call madvise on NULL mappings but it doesn't actually do anything". That is how it should be, and since then hints do not erase entries of sparse mappings. But cutting happens earlier, in another file, and it asks only whether there is a buffer.

Fix: do not cut sparse mappings. Nothing is behind them, so no part of them can need a setting of its own.

**Patch 5, mirror with scratch pages.** On Xe2 and Xe3 (Lunar Lake, Battlemage, Panther Lake) an address space may have page faults **and** scratch pages. Engineers knew what that does (5b658b7e89c3): "If scratch page is not cleared, GPU access of address won't cause page fault because it always hits the existing scratch page mapping." So they remove filler entries whenever something is mapped. For a mirror, that step is left out.

GPU then never faults in mirrored range. It reads zeros instead of memory of program, and all its writes vanish. Prefetching hides this, until program frees that memory: then filler entries come back.

Fix: refuse this combination, so that a program gets an error at once and not wrong results later. Supporting it would need more: clearing filler entries for whole mirror, which often is whole address space, and leaving removed ranges empty.

## 7. Patch 6: cut before it was written

A program can send several map and unmap operations in a single request. If it maps a buffer and unmaps a part of it in same request, what stays has no entries yet, and driver must not skip writing them.

They knew this (5ad6af5c91e9): "If a VMA has not been bound use the maximum page size which will ensure the previous / next REMAP operations are not incorrectly skipped". So they guess biggest page size, 1G. A cut which fits to 1G is still skipped, and what stays never gets entries.

This is least important of all six.

Fix: skip only if something was written.

## 8. What was run

**Driver's own code, no GPU.** A Linux kernel which runs as an ordinary program (User Mode Linux) with a pretend GPU. Requests, records, page tables, page fault worker, eviction and SVM are driver's own code. GPU and its TLB are a small stand-in: it looks into TLB first, then walks real page tables in memory, and forgets only what a flush request of driver names.

| what is done | driver as is | with patches |
|---|---|---|
| hint for 64K of a 256K buffer, eviction, GPU writes to all of it | **48 of 64 writes lost, 48 pages of somebody else damaged** | 0, 0 |
| same with 8M | **2032 of 2048 writes lost, 1281 pages damaged** | 0, 0 |
| hint for all of it, or no hint | 0, 0 | 0, 0 |
| hint about atomic operations or cache setting, then next job | **64 of 64 pages missing** | 0 |
| eviction or hint, unmap a part, GPU uses rest | **page fault never solved** | solved |
| hint on a part of a sparse mapping, later a buffer there | **16 of 16 pages out of reach** | 0 |
| mirror with scratch pages | **0 page faults, 16 of 16 reads are zero, 16 of 16 writes lost** | refused with an error |
| map a buffer across address 1G and unmap its lower half in same request, next job | **2048 of 2048 pages of upper half missing** | 0 |

Each patch alone repairs exactly its own row and no other (patch 2 was tested on top of patch 1, it needs it).

**Random life of an address space**: map, unmap, both in same request, prefetch, hints, evictions and GPU accesses in any order, compared with a simple list of what should be where. Patches 4 and 6 come from there. With all patches: 8 random seeds, 20 kinds of address space, 300 steps each, nothing found.

These tests are **not in this folder**. Kernel rules for bugs found with help of AI ask to keep reproducers out of public, and to hand them to maintainers if they ask (`Documentation/process/security-bugs.rst`).

**Model, in this folder.** `PteNotes.tla`, checked by TLC. `./run.sh` runs all of it in under a minute. No bug is written into it: every action follows a piece of C.

| setup | what is left out | result |
|---|---|---|
| `FixedFaults`, `FixedFaultsScratch`, `FixedJobs`, `FixedJobsScratch` | nothing | holds |
| `WithoutFlush` | patch 1 | **broken**: GPU hits memory of somebody else |
| `WithoutRebind` | patch 2 | **broken**: job does not find its memory |
| `WithoutMark` | patch 3 | **broken**: page fault without end |
| `WithoutSparse` | patch 4 | **broken**: a write is lost |
| `WithoutMirror` | patch 5 | **broken**: a write is lost |
| `WithoutArray` | patch 6 | **broken**: job does not find its memory |
| `WithoutArrayScratch` | patch 6 | **broken**: a write is lost |

## 9. Who can hit it

1. Intel's compute runtime: gives such hints only for shared memory, not for buffers, and uses no scratch pages on these chips. Does not hit it.
2. Mesa: gives only hint "purgeable", and that does not erase entries. Does not hit it.
3. A program which talks to driver directly can hit every one of them. Patch 1 needs a buffer in fault mode, a hint about atomic operations or cache setting on a part of it, and memory pressure later.

So this is not a fire in today's desktops. It is an interface which promises something and does something else, and it is waiting for its first user.

## 10. Files

| file | what |
|---|---|
| `0001-…patch` to `0006-…patch` | fixes. Author is a placeholder and sign-off is missing, only a human may add it |
| `AGENT-INSTRUCTIONS.txt` | for a coding agent on a laptop: prepares patches, stops where a human must sign and send |
| `cover.txt` | letter in front of series (already packed into `AGENT-INSTRUCTIONS.txt`) |
| `PteNotes.tla`, `*.cfg`, `run.sh` | model and its setups |
| `2-FACT-CHECK.md` | every claim, with place to check it |
| `3-NITPICKERS.md` | objections and answers |
