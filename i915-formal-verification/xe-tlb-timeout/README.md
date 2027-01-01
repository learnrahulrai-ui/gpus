# xe: a timeout runs on the wrong queue

The driver has its own queue for timeouts of TLB flushes, so that they never run at the same time as
a GPU restart. One place still used the common queue of the system.

State on 2026-12-24: sent as patch 1/2 of a series on 21 December
(https://lists.freedesktop.org/archives/dri-devel/2026-December/629807.html). An automatic reviewer
noted that the `Fixes:` tag names the wrong commit. Version 2 has the right tag and goes alone;
patch 2/2 is on hold. Found by reading the code, not run on hardware. Written with help of an AI
coding assistant.
