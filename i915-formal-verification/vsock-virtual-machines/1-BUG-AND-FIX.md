# 2 faults in how a virtual machine and its host send data (bugs 53, 54)

Found on 30 December 2026. **Shown on unmodified, released Linux kernels**, not only in a model.

## Words

- **Virtual machine:** a computer made by software, runs inside a real computer, which is its **host**.
- **vsock:** Linux code (`net/vmw_vsock`) which carries data between a virtual machine and its host. Programs open, read and write it with same functions as a network connection.
- **Room:** memory which a receiver keeps free for data that a program has not read yet. Normal size: 262144 bytes (256 KB). Receiver tells sender how much room it has. Sender must not send more. In code: `buf_alloc`, "credit".

## Who is hit

| Linux version | bug 53 (each side waits forever) | bug 54 (messages lost) |
|---|---|---|
| 6.18.0 | no, ran it | no, ran it |
| **6.18.71 (long-term, normal update of 6.18.0)** | **yes, ran it** | **yes, ran it** |
| 6.1, 6.6 long-term, newest update | yes, by source | no |
| 6.12 long-term, newest update (6.12.123) | yes, by source | yes, by source |
| 7.0-rc4 | **yes, ran it** | no, ran it |
| **7.4 (newest release)** | **yes, ran it** | **yes, ran it** |

Same test program each time. No line of it changed. Raw output: `raw-results-2026-12-30.txt`.

## Bug 53: each side waits for other side, forever

**2 beliefs, each true alone:**

1. Receiver: *"Sender may fill my whole room. So I can sleep until 512 KB are there, my room is 1024 KB."*
2. Sender, since January 2026: *"I never have more on its way than my own room, 256 KB."* That rule protects memory of a host, it is a good rule.

**Together:**

| step | receiver | sender |
|---|---|---|
| 1 | room 1024 KB, sleeps in `poll()` until 512 KB are there | room 256 KB |
| 2 | | sends 256 KB, then waits for news from receiver |
| 3 | 256 is less than 512, sleeps on | |
| 4 | sends news only after reading, reads only after waking up | waits |

Nobody ever moves again. Exact border: with 256 KB as wake-up mark it works, with 257 KB it hangs, each time.

**Why a program cannot avoid it:** receiver's program does not know how much room its sender has. Kernel knows it, that number is in each packet.

**It was repaired before.** In December 2023 authors closed another way into this hang and wrote: *"Otherwise mutual hungup for tx/rx is possible"* ([commit 0fe179896811](https://github.com/torvalds/linux/commit/0fe1798968115488c0c02f4633032a015b1faf97)). January 2026 opened a new way ([commit 8ee784fdf006](https://github.com/torvalds/linux/commit/8ee784fdf006cbe8739cfa093f54d326cbf54037)).

**Repair (built and tested on kernel 7.4):** wake receiver when everything has arrived that its sender is able to send. TCP has such a rule already (`tcp_epollin_ready()`). File `0001-vsock-virtio-...patch`, 21 new lines, 2 removed. Since 31 December it reads that size under its lock (`tx_lock`), as `virtio_vsock.h` asks. A second agent had found that gap. `checkpatch.pl --strict` complains only about a missing signature, which a human has to add.

**Test of repair:** same kernel 7.4, same compiler, only this patch differs.

| | without patch | with patch |
|---|---|---|
| receiver asks for 512 KB, sender has 256 KB | never woken | **woken after 0.012 s** |
| 5 control cases | right | right |
| Linux's own 45 tests for vsock | all pass | all pass |

**Proof:** model `Room.tla`, all sizes from 1 to 5 for each room, for wake-up mark and for reading.

| model | result | states |
|---|---|---|
| before January 2026 | passes | 15440 |
| today | **each side waits forever** | stops at 776 |
| with repair | passes | 12072 |
| with repair, but sender is older or not Linux | passes | 17567 |

## Bug 54: message 456 closes a connection, all waiting messages are lost

This is about sockets which keep messages apart (`SOCK_SEQPACKET`). **No setting is needed, all sizes are normal ones.**

**2 beliefs, each true alone:**

1. Sender: *"Receiver has promised 262144 bytes. I count bytes and stay below."*
2. Receiver, since May 2026: *"Each packet costs me 576 more bytes for its label. So I also count packets, and I close a connection which has too many."* That rule protects memory too.

Nobody tells sender about rule 2. There is no field for it.

**Numbers:**

- 262144 / 576 = 455.1. So 455 messages fit, message 456 closes a connection.
- 456 messages of 100 bytes = 45600 bytes = 17 % of promised room.
- **456 accepted without an error, 0 delivered.** Receiver gets "No buffer space available". If sender has finished by then, it never hears of it.
- At 10000 messages per s, a receiver which is busy for 0.046 s is enough.

**What authors know:** in July they made small packets of streams share a label. Their mail says that it *"partially fixes SEQPACKET (with the exception of EOMs, which are kept in separate skbs to avoid overcomplicating the code)"* and that remaining work *"still needs some work to be completed"* ([mail](https://ratatoskr.run/virtualization/2026/07/17230037/t)). EOM = end of message, so with small messages that is each packet. Nobody writes there that a normal connection dies, and their new test covers only streams. No later repair was found (archives of August, September, November, December; October could not be read).

**So:** this is a report about something that worked before, not a new discovery of its cause. `SEQPACKET-REPORT.txt` is ready.

**Way to a repair:** keep a small end mark (4 bytes) for each message inside of shared memory, so that a label is shared by many messages. Then everything that sender was promised fits again. Not written yet.

## Honest limits

- Tests ran inside of 1 computer (`vsock_loopback`), in an emulated machine. Same code serves real virtual machines, but that was not run.
- Bug 53 needs a program which asks for more than sender's room before it wakes up (`SO_RCVLOWAT`). No real program that is hit is known to me.
- Repair of bug 53 was tested in an emulated machine over `vsock_loopback`, not between a real virtual machine and its host. Bug 54 has no repair yet.
- A suspicion that a bigger room makes data slower was measured and is **not** confirmed: 81, 82, 86, 86 MB/s for 256, 512, 1024, 4096 KB.
- I believed that `recv()` hangs as well. That was wrong. Test showed it: only `poll()`, `select()` and `epoll` do.
- Another patch from December 2026 ("wait for EOM before reporting SEQPACKET readable") changes same lines. If that is merged before ours, draft has to be adapted.
- Found with help of an AI coding assistant.
