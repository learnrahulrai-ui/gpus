# GPU cache keeps unsaved data for memory which was already given back

Real bug in Intel's xe driver, on Nova Lake P, in a sequence which its interface allows.
Driver tells GPU cache to save pages A, while pages which are really leaving are B. B goes back to system with unsaved data still in GPU cache. That data can land in RAM later, on top of whatever lives there by then.

Tree used: drm-xe-next `98209c0af1b6`, 2026-12-21. Not run on a real GPU. See section 8 for what was run.

## 1. Words, from zero

| word | meaning |
|---|---|
| buffer | piece of RAM which a program lets GPU use |
| GPU cache | fast memory inside GPU. GPU writes land there and reach RAM later. Driver calls it PPC or L2 |
| unsaved | written by GPU, still only in GPU cache |
| flush | push unsaved data out of GPU cache into RAM |
| page table | table in RAM. For each GPU address it says which page of RAM is behind it. A line in it is an entry |
| map, unmap | put a buffer into page table, take it out again (`VM_BIND` ioctl) |
| request | a map or unmap which a program asked for |
| queued | asked for, but waiting for some event before it runs. Page table stays as it was until then |
| placeholder | a map with no buffer behind it (NULL mapping). Vulkan uses it for huge textures which are only partly loaded |
| scratch pages | option of an address space: addresses with nothing mapped are answered by dummy entries, not by empty ones |
| GuC | small processor inside GPU which carries out flushes for driver |

## 2. Why driver has to flush at all

1. On older chips, GPU saves its whole cache at end of every job. Memory can go back to system without further thought.
2. Nova Lake P skips that while its video engine is off, because it costs time.
3. Driver's own comment says what follows (`xe_device.c`, `xe_device_is_l2_flush_optimized()`):

> The main implication is that we now need to somehow flush non-XA before freeing system memory pages, otherwise dirty cachelines could be flushed after the free (like if Media suddenly turns on and does a full flush)

4. Flushing whole cache at every unmap is slow. So driver makes a list of pages which are leaving, and GuC flushes only those. Its name is page reclaim list.

## 3. Where that list comes from

1. A program asks for an unmap.
2. Driver plans it at once: it reads page table, and writes every page it finds there into its list.
3. Unmap itself runs later, in its turn, behind GPU jobs and earlier requests.

So list shows what page table said **while unmap was planned**, not what it says when unmap runs.

## 4. What engineers believed

They saw that an earlier map may still be queued at that moment. Their guard (`xe_pt.c`, `add_pte_to_prl()`):

```c
/*
 * In rare scenarios, pte may not be written yet due to racy conditions.
 * In such cases, invalidate the PRL and fallback to full PPC invalidation.
 */
if (!pte) {
```

Belief inside it: an entry which is not written yet is empty.

## 5. Where belief breaks

An entry which is not written yet still holds **whatever was there before**. That is empty only if nothing was mapped there before.

| before queued map, address held | entry looks like | what driver does | right? |
|---|---|---|---|
| nothing | empty | flush whole cache | yes |
| another buffer | a good entry | lists pages of that other buffer | **no** |
| a placeholder | not empty, points to page 0 | lists page 0 | **no** |
| nothing, with scratch pages on | not empty, points to page 0 | lists page 0 | **no** |
| a table of small pages, where queued map puts a big page | pointer to a table | flush whole cache, but driver's own debug check fires | works, noisy |

## 6. Walk through

| step | program does | page table | GPU cache |
|---|---|---|---|
| 1 | map buffer X at address A, runs | X | |
| 2 | map buffer Y at A, has to wait for an event | still X | |
| 3 | start a GPU job which writes to A, after step 2 | still X | |
| 4 | unmap A, after step 3. Driver plans it now and notes **pages of X** | still X | |
| 5 | event happens, map of Y runs | Y | |
| 6 | GPU job runs | Y | unsaved data for Y |
| 7 | unmap runs. GuC flushes pages of X | empty | **unsaved data for Y** |
| 8 | program closes Y. Its pages go back to system | empty | **unsaved data for Y** |

From here on, GPU cache may write into pages which belong to somebody else.

Nothing complains: unmap is reported as done, no error, no warning.

## 7. Fix

Do not guess from entries. Driver already keeps a tree of page table updates which did not finish (`vm->rftree`), because later updates have to wait for them. Ask it:

- Is an update of this address still waiting? Flush whole cache.
- Nothing waiting? Page table is up to date, use list as before.

Patch: `0001-drm-xe-Don-t-build-a-page-reclaim-list-from-entries-.patch`, one file, 31 new lines.

## 8. What was run

**Driver's own code, no GPU.** A Linux kernel which runs as an ordinary program (User Mode Linux) with a pretend Nova Lake P. Code from map and unmap requests down to message for GuC is driver's own. GPU, its cache and GuC are simple stand-ins.

| case, unmap of a buffer with 16 pages (2M cases: 512) | driver as is, unsaved pages when memory was given back | with fix |
|---|---|---|
| map finished, over another buffer | 0 | 0 |
| map finished, over a placeholder | 0 | 0 |
| map queued, over empty entries | 0 | 0 |
| map queued, over another buffer | **16 of 16** | 0 |
| map queued, over a placeholder | **16 of 16** | 0 |
| map queued, scratch pages | **16 of 16** | 0 |
| map queued, over another buffer, 2M pages | **512 of 512** | 0 |
| map queued, over a placeholder, 2M pages | **512 of 512** | 0 |

Long random mixes of map, placeholder and unmap: driver as is leaves unsaved pages behind whenever requests are queued, never when none are. With fix: 126 runs, 19232 buffers given back, 0 with unsaved pages. List was still used for 13507 of 20772 flushes, so feature is not thrown away.

This test is **not in this folder**. Kernel rules for bugs found with help of AI ask to keep reproducers out of public, and to hand them to maintainers if they ask (`Documentation/process/security-bugs.rst`).

**Model, in this folder.** `PageReclaim.tla`, checked by TLC. `./run.sh` runs all of it in under a minute.

| setup | guard | result |
|---|---|---|
| `DriverFreshAddress`: each address is used for a single map | as is | holds. This is case engineers had in mind |
| `DriverNothingWaits`: next request comes only after last one ran | as is | holds. This is how Intel's own test for this feature works |
| `DriverBelief`: does list always name buffer which is unmapped? | as is | **broken** |
| `DriverOverBuffer` | as is | **broken**: memory given back with unsaved data |
| `DriverOverPlaceholder` | as is | **broken** |
| `DriverScratchPages` | as is | **broken** |
| `DriverOwnMapping`: every buffer has a permanent extra mapping | as is | holds. This is why Vulkan does not show it |
| `Fixed`, `FixedScratchPages` | fix | holds, and list is used whenever nothing waits |

## 9. Who can hit it

1. Mesa's Vulkan driver queues maps over placeholders, but keeps a permanent extra mapping for each buffer. When that goes away, right pages are flushed. So it is safe, by luck.
2. Intel's compute runtime waits for each map before it goes on. Safe.
3. A program which talks to driver directly, with queued maps and no extra mapping, can hit it.

How often this happens in real life: unknown. I will not invent a number.

## 10. Files

| file | what |
|---|---|
| `0001-…patch` | fix. Author is a placeholder and sign-off is missing, only a human may add it |
| `AGENT-INSTRUCTIONS.txt` | for a coding agent on a laptop: prepares patch, stops where a human must sign and send |
| `PageReclaim.tla`, `*.cfg`, `run.sh` | model and its setups |
| `2-FACT-CHECK.md` | every claim, with place to check it |
| `3-NITPICKERS.md` | objections and answers |
