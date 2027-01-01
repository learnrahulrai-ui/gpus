# Hunt log: storage and virtual machines

Times are UTC.

## 30 December 2026: vsock, bugs 53 and 54

- Method: look for a rule which changed in this year, then for code which still relies on the old rule. 160 files of storage and virtual machine code compared between 6.18 and the tree of 24 December.
- `net/vmw_vsock`: sender's room is `min(peer_buf_alloc, buf_alloc)` since January 2026. Receiver still calculates with its own buffer. Model `Room.tla`: hangs. Then reading of mail threads: nobody mentions it.
- **New way to test:** kernels which Ubuntu has already built (kernel.ubuntu.com/mainline) run in QEMU here, about 10 seconds for a start. No kernel has to be built. Script: `tools/ready-made-kernel/run.sh`.
- Result: 6.18.0 right, 6.18.71, 7.0-rc4 and 7.4 hang.
- Wrong on the way: I expected `recv()` to hang, too. It is woken as a side effect of `sk_write_space()`. Only `poll()` and friends hang.
- Suspicion "bigger receive buffer is slower now": measured, not confirmed (81 to 86 MB/s for all sizes in emulation).
- Packet count limit of May 2026 against messages: model `Count.tla` said "message 456", test says the same: 455 arrive, with 456 nothing arrives.
- Authors know that message sockets were left out of the repair of July. That a connection with default settings dies is written nowhere that I could read. Archive of October could not be opened.

## 30 December 2026, 12:45 UTC: xe, 1 GPU shared by virtual machines, bug 55

- Question: who frees a table or memory, and are really all address caches told before? Read: `xe_lmtt.c`, `xe_mert.c`, parts of `xe_gt_sriov_pf_config.c` and `xe_sriov_pf_provision.c`.
- `lmtt_drop_pages()` uses the inner flush function, which does not know MERT. Commit 1fc309601506 put MERT only into the outer one. Model `Mert.tla`: foreign memory is reached in 6 steps.
- Looked wrong, but does no harm: `pf_release_vf_config()` frees memory **before** it clears the table (other function does it in right order). Virtual machines are already gone when it is called; only a debug file calls it earlier.
- Looked wrong, but does no harm: `xe_mert_invalidate_lmtt()` joins a flush which is already running. All callers hold the same lock, so 2 flushes never overlap, except after a timeout.
- `lmtt_leaf_pt()` shifts its address with the level of the next table. Only an assertion uses it after that.
- Not read yet: `xe_gt_sriov_pf_policy.c`, `xe_sriov_vf_ccs.c`, `xe_guc_relay.c`, `xe_gt_sriov_pf_service.c`, most of `xe_gt_sriov_pf_config.c`, `xe_memirq.c`.

## 30 December 2026, 13:30 UTC: repairs built

- Bug 53: only 1 module built, with gcc 14 against ready-made headers of 7.4 (3 compiler options which gcc 14 does not know were dropped by a small wrapper). Without patch: hangs. With patch: woken after 0.012 s. Linux's own `vsock_test`: 45 of 45 pass both times.
- Bug 55: `xe_lmtt.c` compiles, `xe_lmtt_drop_pages()` now calls `xe_lmtt_invalidate_hw()` in machine code.

## Not yet looked at

ublk (3495 changed lines), zram (1898), zoned storage (1800), guest_memfd (1159), virtio_ring (1128), md-llbitmap (971), iomap buffered I/O (907), zloop (836), iocost (529).
