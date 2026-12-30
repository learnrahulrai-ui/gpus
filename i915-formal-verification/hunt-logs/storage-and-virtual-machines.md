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

## Not yet looked at

ublk (3495 changed lines), zram (1898), zoned storage (1800), guest_memfd (1159), virtio_ring (1128), md-llbitmap (971), iomap buffered I/O (907), zloop (836), iocost (529).
