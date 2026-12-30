# Answers when somebody says "this is just ..."

For human: use these when a find gets dismissed. Every answer is a fact with a number. No opinion is needed.

## Test before a find is shown to anybody

A find goes out only if every answer below is "no".

| They will say "just ..." | Question | Must be |
|---|---|---|
| a unit test failure | Do Intel's own tests notice it? | no |
| a bot failure | Did a bot or tool report it? | no |
| off by 1, a limit, an overflow | Does it need a special or extreme number? | no |
| a missing return check | Does something have to fail before? | no |
| suspend and resume, on and off | Does it need a change of power state? | no |
| solved by a reboot | Is it gone after a restart? | no |
| memory which must be freed | Is it about memory that is lost? | no |
| a backport | Is it already repaired in newest source? | no |
| something for a static analyzer | Is any function wrong when read alone? | no |

Then 3 things must be there: a normal input, a wrong output, and a person who gets hurt.

## Strongest finds, with their facts

### Byte swap (bug 16)
- **Who gets hurt:** user of hashcat, a password recovery program. 32 passwords, every word was in their list. Program finds 17 and says "Exhausted" for 15.
- **Number:** 0xAABBCCDD must become 0xDDCCBBAA. It becomes 0xDDCCCCDD.
- **"A reboot helps":** no. Wrong machine code is made again each time, same wrong number each time.
- **"A test would find it":** releases from 2023 to December 2026 have it.
- **"A static analyzer finds it":** no function is wrong alone. Old and new number may share a register: true. Swap writes 4 bytes, byte after byte: fine, if registers differ. Only together they destroy data.

### 64-bit numbers from wrong registers (bug 52)
- **Who gets hurt:** everybody who keeps 64-bit numbers in a picture, new Intel chips. Result does not depend on picture at all.
- **Number:** parts (1, 2, 3, 4). Right is 17179869187. GPU gives 8589934594.
- **"A test would find it":** 7 releases went out with it, 2.44.0 to 2.44.6.

### Lost lane (bug 50)
- **Who gets hurt:** Intel's own AI toolkit OpenVINO. A file for 8-bit matrix products reads 240 bytes, all from lane 0.
- **"Extreme number":** no. Every matrix whose lanes differ.

### Lost minus (bug 43)
- **Number:** 100 must become -100. It stays 100. In same line, 1 - 100 becomes 101.
- **"Bot failure":** no message, no crash, no warning.

### Clustered reduction (bug 44)
- **Number:** a lane holds 9 and does not take part. After that it holds 5.

### `add_sat(7, 7)` (bug 18)
- **Number:** right is 14. Result is 9223372036854775807. Function exists to protect from overflow, and there is none.

### Linux driver: page faults (bug 1)
- **Number:** 16 waiting faults, 8 workers, 20 ms for each fault, on a test kernel. 323 ms when workers sleep although work is there. 62 ms when they are woken.

### Linux driver: page tables (bugs 9 to 14)
- **Who gets hurt:** another program. GPU can write into memory which now belongs to it.

## What they can still say, and it is true

1. **"You never ran it on a chip."** True for all of them. This is only weak place that matters. Cure: `intel-official-compiler/INTEL-COMPILER-CHECK.md` on any laptop with Intel graphics. By machine code, byte swap, lost minus and clustered reduction are wrong on every Intel graphics chip since Skylake (2015), so an ordinary Intel laptop is enough. After such a run this sentence is gone.
2. **"An AI found it."** True, and it must be said. But nobody has to trust anybody: `ocloc`, Intel's own tool, shows wrong machine code on any computer in a minute.
3. **"Repair is 2 lines."** True for some. Small repair means easy to accept. Work was to find where 2 true beliefs collide.
4. **"Nobody was hit."** True for broadcast (17) and dot product (48): no program is known. Do not start with these.

## Bots

- Mails from Patchwork, CI, LGCI and sashiko-bot need no answer on graphics lists. Read them. Only act if a bot names a real fault.
- **Networking is different:** its rules (`Documentation/process/maintainer-netdev.rst`) expect an answer on list to every review by a bot. Who does not want that should not send patches there.
- A bot cannot dismiss a wrong number.

## What it costs to ignore work near hardware: published cases

| Case | Number | Source |
|---|---|---|
| Meta: 1 character in a program stopped a hidden copy | about 15000 servers per year saved | [Meta](https://engineering.fb.com/2025/01/21/production-engineering/strobelight-a-profiling-service-built-on-open-source-technology/) |
| Google: work below programs, such as memory, copying and packing | nearly 30 % of computing time, more than 20000 machines in 3 years | [Google](https://research.google/pubs/profiling-a-warehouse-scale-computer/) |
| Meta: Linux kernel moves unused memory away | 20 to 32 % of memory per server | [Meta](https://engineering.fb.com/2022/06/20/data-infrastructure/transparent-memory-offloading-more-memory-at-a-fraction-of-the-cost-and-power/) |
| Windows XP: failures which came from drivers | 85 % | [thesis, 2006](https://pdos.csail.mit.edu/~micahbro/NooksSeniorThesis.pdf) |
| Amazon 2025: renting out computers | 18 % of sales, 57 % of profit | [Amazon](https://ir.aboutamazon.com/news-release/news-release-details/2026/Amazon-com-Announces-Fourth-Quarter-Results/default.aspx) |
| Linux 6.18.0 to 6.18.71, a normal update | 456 messages accepted, 0 delivered | [bug 54](vsock-virtual-machines/1-BUG-AND-FIX.md) |
