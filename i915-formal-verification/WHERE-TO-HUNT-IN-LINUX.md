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
| 13 | **Models inside Linux** ("runtime verification"), `kernel/trace/rv` | small | not a bug hunt: you give Linux a rule, and it reports when that rule is broken. 18 such rules are in it | runs on any computer |
| 14 | **Virtual machines on AMD or Intel**, `arch/x86/kvm` | large | guest is told a wrong state although host knows right one | `selftests/kvm`; processor needs `AMD-V` or `VT-x` |

## Best order

1. **Nr 5, if you have an AMD or NVIDIA graphics chip.** `amdgpu`, `nouveau` and `xe` all use these limits. Our 3 patches in `dmem-protection/` were proven on a real AMD chip on 1 January 2027. Look for a line with `vram` in `/sys/fs/cgroup/dmem.capacity`.
2. **Nr 1 and 2.** Maintainer of GPU job scheduler and of `drm_gpusvm.c` is Matthew Brost at Intel, who already answers patches from here. Small code. `amdgpu` and `nouveau` use this scheduler too, so a real chip can test it. Method is same as for bug 1 (sleeping worker) and bug 49 (old pages).
3. **Nr 3 and 4.** Used by all GPU makers, so a find counts for Intel, AMD and NVIDIA at same time. A laptop with 2 graphics chips can test nr 3 for real.
4. **Nr 13.** Best fit for TLA+ knowledge.
5. **Nr 6 and 7.** Nr 6 is same kind as bug 4 (room for replies is never given back). Nr 7 is smallest code of all, a full TLA+ model of it is possible.

NVIDIA chips have a new driver in Rust, `drivers/gpu/nova-core`. It is young and has a public list of tasks, `Documentation/gpu/nova/core/todo.rst`, some for beginners.

## Storage

| Nr | Place | Lines | What can be wrong without any crash | Test without hardware | Maintainers |
|---|---|---|---|---|---|
| S1 | **Disk limits for groups**, `block/blk-iocost.c`, `blk-throttle.c` | 5649 | a group gets less than promised although disk is idle. Same kind as our video memory patches | fake disk `null_blk` | Tejun Heo, Josef Bacik, Jens Axboe |
| S2 | **Disks served by a program**, `drivers/block/ublk_drv.c` | 6125 | kernel and program disagree who owns a request now | `selftests/ublk` | Ming Lei |
| S3 | **Waiting for a free slot**, `lib/sbitmap.c` | 802 | slot is free, sleeper is not woken | `null_blk` | Jens Axboe |
| S4 | **Order of writes on zoned disks**, `block/blk-zoned.c` | 2712 | writes arrive in wrong order | `null_blk` can pretend to be such a disk | Damien Le Moal |
| S5 | **Fast disk in front of slow disk**, `drivers/md/dm-cache-target.c` | 3615 | cache gives old data | files as disks | Mike Snitzer, Mikulas Patocka and others |

## Virtual machines

| Nr | Place | Lines | What can be wrong without any crash | Test without hardware | Maintainers |
|---|---|---|---|---|---|
| V1 | **Memory map of a guest**, `arch/x86/kvm/mmu`, `virt/kvm` | 25662 | host moves a page while guest map is made, guest uses old page. Same kind as bugs 2 and 49 | `selftests/kvm`, processor with `AMD-V` or `VT-x` | Sean Christopherson, Paolo Bonzini |
| V2 | **Who wrote which page**, `virt/kvm/dirty_ring.c` and dirty log | small | guest writes a page, nobody notes it. After a move to another computer guest has old data | `dirty_log_test` | same |
| V3 | **Host and guest talk**, `drivers/vhost`, `drivers/virtio` | 13864 (vhost) | each side believes that other side needs no wake-up | `tools/virtio` | Michael S. Tsirkin, Jason Wang, Eugenio Pérez |
| V4 | **Messages between host and guest**, `net/vmw_vsock` | 11462 | room is counted wrong. Same kind as bug 4. **2 found there on 30 December: bugs 53, 54** | `vsock_loopback`, `tools/testing/vsock` | Stefan Hajnoczi, Stefano Garzarella |
| V5 | **Shared folder of host and guest**, `fs/fuse/virtio_fs.c` | small | guest reads old text | QEMU | German Maglione, Vivek Goyal, Stefan Hajnoczi, Miklos Szeredi |

Left out on purpose: disk timeouts and resets, rebuilding a RAID, reading a journal after a crash, start, stop and sleep of a guest, faults which are already repaired in newest source.

**Best for somebody who wants to work in storage and in virtual machines:** S2, V3, V4, V5. There 2 worlds meet: host and guest, or kernel and program. That is also where 2 true beliefs collide.

Company addresses of maintainers and reviewers in Linux's own list (addresses at kernel.org not counted): storage: Broadcom 15, Red Hat 11, IBM 6, Cisco 4. File systems: Red Hat 8, SUSE 2, Microsoft 2. Virtual machines: IBM 13, Red Hat 8, AMD 6, NVIDIA 6, Intel, Arm and Broadcom 5, Google 3.

## BPF

BPF lets small programs run inside Linux. It needs no hardware, right. It is a bad place for you:
- 105940 lines. Biggest part, checker of those programs, is about allowed number ranges and about security. These are on banned list.
- Many automatic testers and research groups work on it every day.
- Good part: `sched_ext`, where a BPF program decides who may run next. That is nr 9.

## Do not hunt here

- Networking (nr 11 and 12), if you do not want to talk to bots: its rules expect an answer to every review by a bot.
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
