# Where to hunt in Linux without special hardware

State: 30 December 2026. This is a list of places, not of bugs. Paths and test setups were checked in Linux source of 24 December 2026. No bug was searched.

Rule for every place: wrong thing happens while machine is healthy, input is normal, nothing fails and nothing is switched off. See test in `NOT-JUST-A-SMALL-BUG.md`.

| Nr | Place in Linux | Lines | What can be wrong there without any crash | Test without hardware |
|---|---|---|---|---|
| 1 | **GPU job scheduler**, `drivers/gpu/drm/scheduler` | 5380 | a job is ready but nobody starts it; or it starts before data it needs is there | fake GPU in `scheduler/tests` |
| 2 | **Memory shared by programs and GPU**, `drm_gpusvm.c`, `mm/migrate_device.c` | 3619 | page moves while GPU map is made, GPU uses old page | `lib/test_hmm.c` is a fake device |
| 3 | **Fences**: marks which say "work is done", `drivers/dma-buf` | 10352 | mark says done too early, picture shows unfinished work | `st-dma-*.c` tests in same folder |
| 4 | **GPU address maps**, `drm_gpuvm.c` | 3672 | after splitting a map, a part is forgotten | own small test, as for bugs 9 to 14 |
| 5 | **Video memory limits for groups**, `kernel/cgroup/dmem.c`, TTM | 12709 | protected memory is taken anyway | `ttm/tests` |
| 6 | **Talk between virtual machine and host**, `net/vmw_vsock`, `drivers/vhost` | 25326 | room for data is counted wrong, each side waits for other side | `vsock_loopback` needs no virtual machine |
| 7 | **Waiting for a free disk slot**, `lib/sbitmap.c` | 802 | slot is free, sleeper is not woken | fake disk `null_blk`, `ublk` |
| 8 | **Background work and timers**, `kernel/workqueue.c`, `timer_migration.c` | 11023 | worker sleeps although work is there; timer late although processor is idle | `lib/test_workqueue.c` |
| 9 | **Who may run next**, `kernel/sched`, `sched_ext` | large | a program starves on an idle machine | `selftests/sched_ext`; better with 8 or more processor cores |
| 10 | **File copies between computers**, `fs/nfs/delegation.c`, `fs/smb/client` | large | program reads old text although another computer has written new text | server and client in same virtual machine |
| 11 | **Several network ways at same time**, `net/mptcp` | 19080 | fast way is free, data waits on slow way | `packetdrill` |
| 12 | **Wi-Fi rules**, `net/mac80211` | large | sender and receiver disagree about order of packets | `mac80211_hwsim` makes fake Wi-Fi cards |

## Best for you, in this order

1. **Nr 1 and 2.** Maintainer of GPU job scheduler and of `drm_gpusvm.c` is Matthew Brost at Intel, who already answers your patches. Small code. Method is same as for bug 1 (sleeping worker) and bug 49 (old pages).
2. **Nr 3 and 4.** Used by all GPU makers, so a find counts for Intel, AMD and Nvidia at same time.
3. **Nr 6.** Same kind as bug 4 (room for replies is never given back).
4. **Nr 7.** Smallest code of all. A full TLA+ model of it is possible.

## BPF

BPF lets small programs run inside Linux. It needs no hardware, right. It is a bad place for you:
- 105940 lines. Biggest part, checker of those programs, is about allowed number ranges and about security. These are on banned list.
- Many automatic testers and research groups work on it every day.
- Good part: `sched_ext`, where a BPF program decides who may run next. That is nr 9.

## Do not hunt here

- Readers of network packets and of disk formats: automatic testers find these faults.
- Code after an error, switch-off, sleep and wake-up: banned list, and static tools do it.
- Drivers for hardware you do not have.

## What your laptop must have

| Needed | Why |
|---|---|
| 4 processor cores, better 8 | things must really happen at same time |
| 8 GB memory, better 16 | a virtual machine with own kernel |
| 30 GB free disk | source and built files |
| virtualization switched on (`VT-x` or `AMD-V`) | fast virtual machine. Without it, User Mode Linux still works |

Show what you have:

    lscpu | grep -E 'Model name|^CPU\(s\)|Virtualization'; free -h | sed -n 2p; df -h ~ | tail -1; lspci -nn | grep -iE 'vga|display|network|ethernet'; uname -r
