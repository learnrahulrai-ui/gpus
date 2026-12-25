# Hostile questions, and answers

**1. "Your model of our chip is wrong."**
You do not need my model. Rotate: read `rol` in final machine code where source asks right. Byte swap: read four lines of machine code printed by Intel's own tool: byte 0 goes over byte 3, then byte 3 goes back to byte 0. No chip can bring old byte 3 back.

**2. "Maybe all moves read before any writes."**
Second move carries a wait mark for first one (`{@2}`, `{I@1}`). Compiler itself orders them one after another.

**3. "Was it triggered on real hardware?"**
Not by us yet. `check/igc-check.c` does it in seconds. For rotate somebody else already saw it on a real UHD 770 (TornadoVM issue 1339).

**4. "Works for me."**
Rotate: which LLVM is your build made with? With 21 or newer `rotate(x, 32 - y)` is right by luck; try `rotate(-x, 7)`.
Byte swap: swap four numbers inside that `if`, not one. With one to three compiler removes jump, uses another register, and result is right.

**5. "Is this undefined behaviour in your kernel?"**
No. Shifts are smaller than 32, numbers are unsigned, no pointer tricks. For rotate, OpenCL defines amounts beyond width ("usual shift modulo rules").

**6. "Known already."**
Searched Intel's issue list with many words on 24 December 2026 (list in 2-FACT-CHECK.md), nothing. If you know an entry, please link it.

**7. "Issue 414 was about bswap."**
That was 64-bit swap with 16 lanes, closed in July. This is 16-bit and 32-bit swap, and 2.44.5 from December still does it.

**8. "Why did nobody notice?"**
It needs a jump that stays, and numbers which are used after it. Many programs swap everything or nothing. When it hits, there is no crash, only wrong numbers.

**9. "Which optimisation switches it off?"**
Not needed to understand it. Workaround for users: write swap result into a new variable and make it before `if`, without `if` around it.

**10. "Your repair costs a register and a move."**
Only when source and result really share a register. Otherwise code stays same.

**11. "Why not forbid sharing in register sharing step?"**
Also possible: tell that step that byte swap needs its own result register. That is cleaner for one more reason: no extra copy. Your choice.

**12. "Why not repair rotate in last stage?"**
Possible, but then it must add a move for each minus. Better not to put minus there. Their own manual says it is not allowed.

**13. "`rotate(x, 32 - y)` is fine in newest build."**
Only because newer LLVM rewrites it. Intel's documentation calls LLVM 17 its production version, and that one has no such rewrite. `rotate(-x, 7)` is wrong in newest build too.

**14. "Broadcast: 32 lanes are rarely used."**
On Lunar Lake and newer, compiler picks 32 lanes by itself for small kernels.

**15. "Which programs are hit?"**
Rotate: XMRig, kawpowminer, ProgPoW. Their own unchanged code comes out wrong (table in 2-FACT-CHECK.md).
Byte swap: none known by name. About 120 real kernel files tried (hashcat, darktable, X-ray science, image filters), no victim. But "if data has other byte order, swap these four words" is ordinary code.
Broadcast: not searched.

**15b. "Miners do not support Intel."**
True, they name AMD and Nvidia. They are proof of something else: this way to write "rotate right" is normal in public code, and compiler gets it wrong. A compiler must translate it right for everybody.

**16. "Did an AI find this?"**
Yes, with a random tester built for it. Every claim can be repeated with commands in `2-FACT-CHECK.md`.

**17. "Is it a security problem?"**
Not claimed. It is wrong arithmetic. Somebody who uses such code for encryption gets wrong output, not a secret leaked.

**18. "Lost minus: who writes such code?"**
Anybody who works with 16-bit numbers and updates them in place: `v = -q`, `v = y - q`, with a second use of `q`. No tricks in it.

**19. "Lost minus: is -(-32768) your problem?"**
No. Nearly every number comes out wrong, not only special ones.

**20. "Clustered reduction: result of an inactive lane is undefined."**
Nobody reads result of an inactive lane here. Old value of `x` in that lane is destroyed. That value is defined.

**21. "Clustered reduction inside control flow is not allowed."**
It is: "need not be encountered by all work items in a sub-group executing the kernel".
