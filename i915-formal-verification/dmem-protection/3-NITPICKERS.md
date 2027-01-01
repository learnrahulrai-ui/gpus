# Objections and answers

Words, so this file stands alone:

- **VRAM**: fast memory on a graphics card. There is little of it. A **buffer** lives there, or in normal RAM where it is slow for GPU.
- **Eviction**: VRAM is full, kernel throws a buffer of somebody out into RAM. **Asker** needs room, **victim** may lose a buffer.
- **TTM**: shared part of Linux which does this for Intel xe, AMD amdgpu and nouveau.
- **Group** (cgroup): programs which Linux treats together. Groups sit inside groups. **Root** is at top and holds everything.
- **`dmem.min`** of a group: hard promise, its memory stays under any conditions. **`dmem.low`**: soft promise, stays as long as something unprotected can go instead.
- **Inherited protection**: child without own setting gets a share of what its parent does not hand out by name. Meant against strangers outside of parent.
- **Bug in one line**: since August 2026 kernel judges a victim from nearest group which it has in common with asker, and three places around it still assume that everybody is judged from root. So promises are ignored between strangers, programs overwrite each other's verdict, and programs in background throw each other out without end.

Claim numbers point into `2-FACT-CHECK.md`.

## "There is no bug"

**1. If limit is root, evicting anything is right: everything is below root.**
That was true for question "a group has hit its limit, whose memory must go?". Root has no limit, so it was never asked (claim 3). Now same argument means "from where do we judge?". For that question code has a path which looks from root and respects promises (claim 5). Shortcut sits in front of it.

**2. Protection is best effort.**
`dmem.low` is, `dmem.min` is not (claims 16 to 19). And best effort means "unless there is nothing unprotected left". Here soft protected memory goes although unprotected memory is there.

**3. Threads may race, this is only a heuristic.**
For normal RAM that is so: a stale value shifts some pressure. Here it is a yes or no about a hard promise, for one buffer after another. In my run a fully hard protected group lost buffers.

**4. Such races existed before August.**
Only if a group had hit `dmem.max` at same time. Otherwise everybody looked from root and wrote same result. My test did not find a lost buffer in old state.

**5. Moving buffers back and forth is normal when VRAM is full.**
Not here. TTM has a rule against it: only stronger may push weaker out (claim 26). Without any `dmem` settings, or before August, same programs cause no eviction at all: what does not fit stays in RAM. AMD's driver avoids moving buffers back for each job on purpose, "because that causes to much overhead on each CS when there is VRAM pressure" (claim 28, CS is a job).

**6. Programs in background are idle.**
Then nothing happens. But a browser with a video, a chat with an animation, a second screen: each job of GPU asks for its buffers.

**7. This needs settings which nobody uses.**
A tool sets them, author of this kernel change wrote it, and tells people to install it with 7.3 (claims 29 to 32).

**8. Nobody reported it.**
True, I found nothing either. What a user sees is "helper does not help" or "it stutters". Nothing is logged.

**9. amdgpu has a budget for moving buffers, that stops a fight.**
It does not. Budget only decides between lists "VRAM" and "VRAM, else RAM" (`amdgpu_cs.c:847` to `:865`). VRAM comes first in both of them (`amdgpu_object.c:141`, `:190`), and a protected asker may push in either case.

**10. xe asks only for buffers which were thrown out before.**
Right, and that is what keeps it going: whoever was thrown out asks again, and throws out buffers of somebody else, who asks again. Pretend card does same as xe there.

## "Your evidence is weak"

**11. No real graphics card.**
Not true any more: all three flaws and their fixes were shown on a real AMD chip with Linux 7.4 on 1 January 2027. Not on Intel or NVIDIA. All three flaws are decisions: who may be thrown out. Card decides nothing here.

**12. Your pretend card has 64 buffers, that is not realistic.**
Flaws do not depend on size. Flaw 1 is a shortcut without any size in it. Flaw 3 needs only "not everything fits".

**13. Fight only appears because your card has pinned memory.**
Right: fight needs a card which is so full that somebody asks in vain. Driver's own fixed memory makes that so. Every real card has some.

**14. Models prove nothing about C code.**
They do not. They answer another question: is there any tree of groups, any setting, any order of requests, where fixed rules still fail? Up to two inner groups and three programs, there is none. C code is what ran in test kernel.

**15. Send reproducer.**
Available on request, privately. Kernel rules ask for that when AI helped to find a bug (`Documentation/process/security-bugs.rst`).

## "Your fix is wrong"

**16. Patch 1: why not let TTM pass nothing instead of root?**
Would work for TTM. But then shortcut stays for next caller: function takes "place to look from", and one value of it silently means "ignore all protection". Without it, root and nothing mean same.

**17. Patch 1: after it, kernel workers cannot make room any more.**
They can take everything which is not protected, and soft protected memory too if they insist. Only hard protected memory is out of reach, and that is what documentation promises. It was so before August, too.

**18. Patch 1: with helper settings, a game cannot push out an idle service with much VRAM.**
True, helper protects every service as much as game (claim 29). Kernel does what it is told. Before August it was same. It would be better if tool protected only game, but that is not for kernel to guess.

**19. Patch 2: why not take a lock around calculation?**
Then every program which looks for a victim would wait for every other one, for each buffer it looks at, on all cards. Calculation without writing needs no lock at all.

**20. Patch 2: why a new function in `mm/page_counter.c`?**
Because formula lives there (`effective_protection()`), and a copy of it in dmem code would drift. Old function stays as it is for normal memory. It warns itself that it is not made for this use (claim 9).

**21. Patch 2: is result same as before?**
Yes, if nobody interferes: compared on 4 million random trees. One difference on purpose: groups without any usage are not skipped, because result is no longer kept anywhere.

**22. Patch 2: loop over parents for each step, that is quadratic.**
In depth of tree only, and a desktop has about five levels. Old code walked through all groups which come before victim in tree.

**23. Patch 2: values can still change right after reading.**
Of course, and nobody can prevent that without stopping all allocations. But now each answer belongs to question which was asked. Before, it could be an answer to a question of somebody else.

**24. Patch 3: why not simply judge asker from its parent?**
Then a child without own setting could not win against strangers, although its parent is protected. That is wanted (claim 14), and my test checks that it still works.

**25. Patch 3: check at start still uses root.**
At that point nobody knows whose buffer will be looked at. From root, a group also gets what its parents leave over, so this is a generous first question. Strict check comes per victim.

There is a case where root is stricter: a protected child below a parent with less protection. Then child gets no extra help in making room. That is as before, and documentation says so: "Effective min boundary is limited by memory.min values of ancestor cgroups."

**26. Patch 3 costs time for each victim.**
Answer is kept as long as nearest common group stays same, which is common. Together with patch 2, looking at 60 buffers got cheaper on a system with many groups, not more expensive (section D of fact check).

Measured with released Linux 7.4 and patches as livepatch, pretend card of 512 MB, new buffers of 64 KB while memory is full: no promise, soft promise and hard promise take same time with and without all patches. Soft promise is about 17 times slower than no promise there, because TTM looks at all buffers, but that is so without patches too.

**27. Patch 3: can group behind remembered answer go away?**
No. It is a parent of asker's own group, and that one is held during whole walk. Children hold their parents.

**28. With `dmem.min`, a group still throws out its own buffers first.**
Right, and patch 3 leaves that as it is. It is known since August. An earlier version of patch 3 repaired it, but then each new buffer had to look at all other buffers first, which was 8 times slower on a real chip. That needs its own patch and its own discussion.

## "Your process is wrong"

**29. Three patches, two subsystems.**
Same cause, same commit in `Fixes:`. Each stands on its own. Take any subset.

**30. AI wrote this.**
AI helped with search, tests, patches and messages, and messages say so. Sign-off is a human's, who read it and answers for it.

**31. Why Cc stable?**
A documented hard guarantee does not hold in released kernels 7.3 and 7.4.

**32. Is it a security bug?**
A program can push memory of others out of VRAM, so it can make them slower. It cannot read or change anything. What to call that is for human who sends it, and for maintainers, to say. It goes to public list either way: kernel rules say that a bug found with help of AI must be treated as public.
