# xe: memory goes back to the system while the GPU can still reach it (userptr)

- **Userptr**: ordinary program memory which the GPU uses directly. Before Linux takes such memory
  away, the driver has to erase its page table entries, make the GPU forget old ones (flush its
  TLB) and wait for that.
- **Bug**: when two such requests overlap, the second one finds "already erased". So it neither
  flushes nor waits. The flush of the first one is still on its way. Pages go back too early.
- **Fix**: if a flush is on its way, wait for it.

State on 2026-12-24: version 1 is on the list
(https://lists.freedesktop.org/archives/intel-xe/2026-December/156581.html). An automatic reviewer
found a useless call in it. Version 2 (`v2-0001-*.patch`) removes that call. Not run on Intel
hardware, not reproduced. Found and written with help of an AI coding assistant.

| file | content |
|---|---|
| `UserptrDeferredTlb.tla`, `*.cfg` | TLA+ model. `Bug.cfg` breaks `ReturnedMeansUnreachable`, all `Fixed*.cfg` hold |
| `0001-*.patch`, `v2-0001-*.patch` | both versions, author left as placeholder, no sign-off (only a human may add it) |
| `cover-v2.txt` | notes for reviewers |
| `AGENT-INSTRUCTIONS-v2.txt` | steps for a coding agent. It prepares everything and stops where a human signs and sends |

Run the model: `java -cp tla2tools.jar tlc2.TLC -config Bug.cfg UserptrDeferredTlb`
