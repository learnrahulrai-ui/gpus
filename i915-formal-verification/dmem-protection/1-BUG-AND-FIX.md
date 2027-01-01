# Linux promises video memory to a program, and takes it away anyway: three flaws, three fixes

Real flaws in shared Linux code which decides **who loses video memory when it is full**. Drivers for Intel (xe), AMD (amdgpu) and NVIDIA cards (nouveau) all use it. Released kernels 7.3 and 7.4 have these flaws. Gaming helper tools which people install today set up exactly what is needed to run into them.

Nothing has to fail for them: no error, no crash. Kernel does exactly what is written there, and that is not what was promised.

Tree used: `98209c0af1b6`, 2026-12-21. Same code in every newest tree of 2026-12-23. All three flaws and their fixes were shown on a real AMD chip, see below and section 7.

**Flaw 1 was shown on a real AMD chip on 31 December 2026 and 1 January 2027, and so was its repair.** A game has a hard promise of 384 MB and uses 307 MB. Then a stranger asks for 409 MB. What is left to the game:

| Linux | Game keeps |
|---|---|
| 7.0 | 307 MB |
| 7.4 | 6, 0 and 59 MB in 3 runs |
| 7.4 with patch 1, loaded as a livepatch | 307 MB |

## 1. Words, from zero

| word | meaning |
|---|---|
| video memory (VRAM) | fast memory on a graphics card. There is little of it |
| buffer | piece of memory which a program lets GPU use. Lives in VRAM, or in normal RAM where it is slow for GPU |
| TTM | shared part of Linux which moves buffers between VRAM and RAM. Most drivers for cards with own memory use it |
| eviction | VRAM is full. TTM throws a buffer of somebody out into RAM to make room |
| asker | program which needs room (kernel says "evictor") |
| victim | program whose buffer may have to leave (kernel says "evictee") |
| group (cgroup) | set of programs which Linux treats together. Groups sit inside groups, so they form a tree. At its top is root, which holds everything |
| `dmem.min` | setting of a group: hard promise. Documentation says about this kind of setting: memory "won't be reclaimed under any conditions" |
| `dmem.low` | setting of a group: soft promise. Memory stays unless there is nothing unprotected left to take |
| inherited protection | parent is protected, child has no setting of its own. Then child gets a share of what parent does not hand out by name. Meant against programs outside of that parent, not between its children |
| stranger | program which has only root in common with victim |

## 2. How kernel decides

VRAM is full, a program asks. TTM walks through buffers, oldest first, and for each buffer it asks two questions:

1. May asker push somebody out at all? Only if asker is protected (or if its driver insists on VRAM).
2. May this victim be pushed out? Only if victim is not protected.

There is one more rule behind it, and it is what keeps things calm. Engineer who wrote this put it well in cover letter: "only protected allocations can evict unprotected ones, never the other way around". If a program can only take from somebody weaker, nobody can take it back, so buffers come to rest.

"Is this group protected?" has no answer by itself. It depends on **from where you look**:

- From root: child of a protected parent is protected, because parent is.
- From parent: same child is not protected against its own siblings, because parent's promise is meant against strangers, not between siblings.

So for each asker and victim, somebody has to choose a place from which to look.

## 3. How it was born

Until August 2026 kernel looked from root (except when a group had hit a limit of its own). That had a problem: a game with its own promise could not win against its siblings, because from root all of them looked protected, by inheritance.

So a change was made (`3d33e9c726d6`, "drm/ttm: Use common ancestor of evictor and evictee as limit pool"): look from **nearest group which asker and victim have in common**. That is a good idea and right for its purpose. But three places in code still assumed that everybody is always judged from root:

| flaw | what old code believed | what is true since that change |
|---|---|---|
| 1 | "somebody gives me root" can never happen, so I may do anything then | root arrives all the time: whenever two programs share nothing below it |
| 2 | everybody looks from root, so I can write result into group itself | every asker looks from somewhere else, and they overwrite each other's result |
| 3 | asker is judged from root | victim is judged from somewhere else. So same program counts as protected when it asks, and as unprotected when it is asked |

I took back only this change and ran everything again: all three flaws disappear. (Patch numbers in this folder: fix 1 is `patch-1-alone`, fixes 2 and 3 are `after-patch-1`.)

## 4. Flaw 1: strangers are not protected from each other

Function which answers question 2 has an old shortcut in it:

    if (!parent_dmemcs(limit_pool->cs))
            return true;

In words: "if place to look from is root, victim may always be evicted". When it was written (2024), place to look from was "group which has hit its own limit", and root has no limits. So this line could never run.

Now caller hands in nearest common group. For a system service and a game of a user that is root. So this line runs, and skips protection completely, even hard one.

| step | what happens | game holds |
|---|---|---|
| 1 | game is protected, VRAM is full | 48 of 48 |
| 2 | a system service asks for memory. Groups meet only at root | |
| 3 | shortcut says: may always be evicted | |
| 4 | service gets its memory | **8 of 48** |

Without any protection settings, game keeps 48. So a setting which should protect a game is what makes it lose.

Kernel's own workers live in root, so they skip protection against everybody.

**Fix 1**: remove shortcut. Code below it already handles root correctly.

## 5. Flaw 2: verdict lies in a shared place

"How much of this group is protected" is calculated, **written into group**, and then read from there. Between writing and reading, another program may do same thing for same group, but looking from another place.

| processor A: stranger looks at group X | processor B: sibling looks at same group X |
|---|---|
| looks from root: X is protected, writes that down | |
| | looks from parent: X is not protected against siblings, writes that down |
| reads: "not protected" | |
| throws out a buffer of X | |

So a group loses memory although every byte of it is covered by a hard promise.

Memory controller for normal RAM has same weakness, and its engineers know it ("not robust enough to keep the protection invariant", `include/linux/memcontrol.h:589`). For RAM it only shifts some pressure. For VRAM it is a yes or no, and a wrong yes throws a buffer out. Function which does this calculation even has a warning on top: "This function is not stateless! It can only be used as part of a top-down tree iteration, not for isolated queries." VRAM code uses it for isolated queries.

**Fix 2**: calculate on path from top to group, hand result back to whoever asked, write nothing down. And hand out usage which belongs to it: my own first version read usage again afterwards, and in 60000 rounds one buffer still got lost, because a new one had arrived in between.

Side effect: for each buffer it looked at, old code walked through all groups which come before victim in tree. New code only looks at its parents. Time for 1 question, released Linux 7.4 in QEMU (1 January 2027), so look at how it grows, not at absolute numbers:

| other groups | as is | with fix 2 |
|---|---|---|
| 0 | 0.3 µs | 0.3 µs |
| 100 | 2.6 µs | 0.1 µs |
| 1000 | 25 µs | 0.2 µs |
| 3000 | 114 µs | 0.2 µs |

That matters for computers with many containers. NVIDIA's open driver asks this function too (`memacct.c` in 620.85.02): after each allocation, and before and after each free.

## 6. Flaw 3: asker and victim are judged from two places

Question 1 (asker) is still answered from root. Question 2 (victim) is answered from nearest common group. Take two ordinary programs in background, without own settings, below a protected parent:

- When browser **asks**, it is judged from root: protected, by inheritance. It may push.
- When browser is **victim** of chat, it is judged from their parent: not protected. It may be pushed.
- Same for chat.

So each of them is strong when it asks and weak when it is asked. Rule from section 2 is broken: they can take from each other, in both directions.

| step | what happens |
|---|---|
| 1 | VRAM is too small for game, browser and chat |
| 2 | browser draws. It brings its buffers back and throws out chat's |
| 3 | chat draws. It brings its buffers back and throws out browser's |
| 4 | step 2 again, without end, although nobody asks for anything new |

Without any protection settings nothing moves at all: what does not fit stays in RAM.

Author asked for exactly this property in cover letter of same series: "without being prone to ping-ponging". And explained in March why judging asker from root should be safe: it is "the most conservative estimate". That is true for promises which ancestors limit. It is not true for inherited ones: seen from root, they are added on top.

**Fix 3**: judge asker from same place as victim. Remember answer, because most victims share it. Own buffers stay as they are today: with a hard promise, a program may still throw out its own buffers first (known upstream since August).

## 7. What was run

**Kernel's own code, no GPU.** A Linux kernel which runs as an ordinary program (User Mode Linux). TTM, group controller and groups are real, programs are real processes in real groups. Card is pretended: 64 buffers of VRAM, moving a buffer only changes where it is booked. Placement lists are copied from xe and amdgpu.

Settings "helper" are exactly those which `dmemcg-booster` and KDE's foreground booster write.

| what is done | kernel as is | with fixes | flaw |
|---|---|---|---|
| hard protected group directly below root, stranger asks | keeps **16 of 48** | 48 | 1 |
| same, a kernel worker asks | keeps **16 of 48** | 48 | 1 |
| helper settings, game in front, a system service asks | game keeps **8 of 48** | 48 | 1 |
| helper settings, game and a system service just keep working, 10 rounds of jobs | **400 evictions** | 0 | 1 |
| several processors, two groups, all of their memory hard protected | groups lose **about 26000** buffers to each other. With fix 1 alone still **1 to 56** | 0 | 1, 2 |
| helper settings, two programs in background keep working, 10 rounds of jobs | **400 evictions** | 0 | 3 |
| hard promise only for parent, one child with soft promise, 10 rounds of jobs | **380 evictions** | 0 | 3 |
| hard protected group asks for more while a stranger holds unprotected memory | throws out its own | same, left as it is | |
| child without setting against a stranger outside (wanted, must keep working) | gets its memory | gets its memory | |
| same desktop tests without helper settings | 0 evictions | 0 evictions | |

Same tests on a kernel without that change of August: all good. So all of this was born there.

No fix is spare: after fix 1 alone, and after fixes 1 and 2, rows for flaw 3 still fail.

TTM's own test suite passes, also with final patches on newest tree of 1 January 2027. Old and new way to calculate were compared on 4 million random trees: no difference as long as nobody interferes.

**Released Linux 7.4, in QEMU, with Ubuntu's own `ttm` module, on 1 January 2027.** All three fixes were loaded as a livepatch. Same pretend card, same cases as in table above: fight and promise cases go from 400, 400 and 380 evictions to 0, and from 16, 16 and 8 MB to all 48 MB. Cases which were right before stay right. Several processors: 3993 and 4802 buffers lost without fixes, 0 with them, while 13190 buffers moved.

**Real chip.** AMD Renoir with 512 MB of VRAM, Linux 7.4, 1 January 2027. Fixes 2 and 3 as livepatch on top of fix 1, switched on and off while Linux runs:

| | only fix 1 | with fixes 2 and 3 | only fix 1, again |
|---|---|---|---|
| flaw 3: a program asks for 384 MB and takes from its neighbour in same group | **198 MB** | 0 | **154 MB** |
| flaw 2: 12 programs at same time for 25 seconds, hard promise ignored | **17 times** | 0 | **38 times** |
| new buffers of 64 KB per second, VRAM full, program has a hard promise | 23423 | 23220 | 25294 |

Pretend card and test programs are **not in this folder** for public. Kernel rules for bugs found with help of AI ask to keep reproducers private and to hand them to maintainers if they ask (`Documentation/process/security-bugs.rst`).

**Formal models, in this folder.** `./run.sh` checks all of them in under two minutes. Old and new rules are both translated from C.

`Judges.tla`: who may push whom. It starts from **every** tree with up to two inner groups and three programs, with every choice of settings, and tries every order of requests.

| setup | what it asks | result |
|---|---|---|
| `Today_Fight` | do buffers come to rest? | **no**: endless fight |
| `Today_Promise` | is a hard promise ever broken? | **yes** |
| `OnlyFix1_Fight` | is fix 1 enough? | **no**: endless fight |
| `OnlyFix3_Promise` | is fix 3 enough? | **no**: promise broken |
| `Fixed_Fight`, `Fixed_Fight_MoreLow`, `Fixed_Fight_MoreMin` | do buffers come to rest? | yes, in all trees |
| `Fixed_Promise` | is a hard promise ever broken? | never |
| `Today_Soft` | is soft protected memory taken by somebody who is not stronger? | **yes** |
| `Fixed_Soft` | same | never |

`Verdicts.tla`: several programs ask at same moment.

| setup | result |
|---|---|
| `Shared_Verdict` (today) | **hard promise broken** |
| `Private_Verdict` (fix 2) | holds |
| `Private_Siblings` | siblings can still take from each other, as wanted |

## 8. Who runs into it

1. People who play games with little VRAM and installed `dmemcg-booster` (one click in CachyOS, package in AUR) with KDE's foreground booster or gamescope, on kernel 7.3 or newer. Author's blog tells everybody else to do same once their distribution has 7.3.
2. Anybody who sets `dmem.min` or `dmem.low` for groups directly below root, for example `system.slice` and `user.slice`.
3. Without any `dmem` settings: nobody. Settings are needed for all three flaws.

I found no report from a user. A user would only see "helper does not help" or "it stutters".

## 9. What fixes do not do

- Helper promises memory to **every** system service, not only to game. After fixes, a game cannot push out an idle service which holds much VRAM. That is what settings say, and it was so before that change in August too. If tool wants something else, tool has to change.
- Who pays for a buffer which a kernel worker brings back is another open problem (discussed on list in December 2026 by somebody else). Not touched here.

## 10. Files

| file | what |
|---|---|
| `patch-1-alone/` | fix 1, sent on 1 January 2027 |
| `after-patch-1/` | fixes 2 and 3 and a letter in front of them, to send after fix 1 is applied. Author is a placeholder and sign-off is missing, only a human may add it |
| `Judges.tla`, `Verdicts.tla`, `*.cfg`, `run.sh` | models and their setups |
| `2-FACT-CHECK.md` | every claim, with place to check it |
| `3-NITPICKERS.md` | objections and answers |
