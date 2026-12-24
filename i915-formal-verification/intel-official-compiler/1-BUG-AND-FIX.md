# Intel's official graphics compiler gives wrong answers: what, why, repair

State on 2026-12-24: not reported yet, not run on a real Intel chip. Found and written with help of an AI coding assistant.

## Words first

- **Graphics chip**: runs one small program many times side by side. Each copy is called a **lane**.
- **OpenCL, SYCL, oneAPI**: ways to write such programs. Used by science, video, password tools, AI.
- **IGC**: Intel's own official compiler. It turns those programs into machine code. Same compiler on Linux, on Windows and in data centers. (It is not Mesa. Mesa is another project, for games.)
- **Register**: a small memory slot inside chip. A 32-bit slot holds four bytes.
- **Byte swap**: turn order of bytes around. Needed all the time: network data, file formats, checksums, encryption, because machines disagree about byte order.

## How I found it

1. I wrote a program that makes up random small OpenCL kernels and calculates right answer by itself.
2. Intel's compiler translates them. No chip needed.
3. My model of an Intel chip executes that machine code.
4. Where answers differ, a tool shrinks that kernel until only a few lines are left.
5. Then I read machine code by eye, and look for reason in Intel's public source.

About 40 kernels per half second, so many thousand tries per minute.

---

**New on 24 December, from 09:30 UTC on: D, E, F, G, H, I.** D, E, H, I are in every version since at least 2023. Code of all six is in today's source.

**Repairs are compiled and tested now (24 December, 10:15 UTC).** I built Intel's compiler from today's source, without and with all repairs:

| | today's source, untouched | with all repairs |
|---|---|---|
| tests of this folder's check program, in chip model for Arc A-series and Battlemage | rotate, byte swap, D, E, G, H, I wrong | all right |
| few thousand random programs | about 2 of 1000 wrong | about half of that; the rest are other small faults |

Only C (broadcast) could not be run in this build, a helper library of this machine is too old for it. Nothing was run on a real chip.

## Which is strongest?

| | A. rotate | B. byte swap | C. broadcast | D. lost minus | E. clustered reduction | F. red and blue | G. halves | H. sign of byte product | I. dot product |
|---|---|---|---|---|---|---|---|---|---|
| visible in Intel's own machine code | yes | yes | yes | yes | yes | yes | yes | yes | yes |
| real program found which is hit | yes, XMRig and relatives | yes, hashcat (see 4-HASHCAT.md) | not searched | search is running | search is running | search is running | search is running | search is running | search is running |
| seen on a real chip | yes, the rotate itself (rotate of -x, and rotate by abs) on UHD 770, TornadoVM #1339/#1338 | not yet | not yet | not yet | not yet | not yet | not yet | not yet | not yet |
| chips | Ice Lake (2019) and newer | all since Skylake (2015) | newest ones and data center | all since Skylake (2015) | all since Skylake (2015) | all, with newer compiler versions | newest ones and data center | Skylake (2015) to Meteor Lake, Arc A-series | Tiger Lake (2020) and newer |
| repair | very small | small | small | very small | very small | small | small | very small | very small |

---

# A. Rotate goes in wrong direction   (report this first)

**Rotate**: push bits to left, what falls out comes back in on right side. Building block of encryption, checksums, random numbers.

Usual way to write "rotate right by y":   `rotate(x, 32 - y)`   or   `rotate(x, -y)`.

What comes out: rotate LEFT by y. Also `rotate(-x, 7)` gives `rotate(x, 7)`: minus is gone.

**Why, step by step**

1. Many chip instructions can take a minus sign along on their input for free. Compiler loves that: it saves a step.
2. Function that handles rotate asks for its inputs with "minus allowed".
3. But rotate instruction of chip has no place for a minus. Intel's own manual says so: "Source Modifier: false" (documentation/visa/instructions/ROL.md).
4. Last stage throws minus away without a word.

**Where**: `MatchFunnelShiftRotate()` in `IGC/Compiler/CISACodeGen/PatternMatchPass.cpp`. Still so in today's source.

**Repair**: ask for inputs with "minus not allowed". Two words, see `draft-fix/DRAFT-rotate.patch`.

**A real program is hit**

- XMRig is a well-known open program for mining. It has this line, and so have its relatives kawpowminer and ProgPoW:

      #define ROTR32(x, n) rotate((x), (uint32_t)(32-n))

- For KawPow it writes itself a new random program every few minutes. I let its own unchanged code write four of them and gave them to Ubuntu's normal Intel package.
- Three of them ask for "rotate right" by an amount taken from data. In machine code no "rotate right" is left. All became "rotate left". Results are wrong.
- Fourth one happens to have no such rotate. It is right. Same program, same compiler: only this rotate makes a difference.
- Honest: these miners name AMD and Nvidia as their cards, not Intel. XMRig's code does know a setting "INTEL".

**A real chip shows this bug itself** (not a relative): TornadoVM, issue #1339 and PR #1338, Intel UHD 770, compiler 1.0.16510. `rotate(-x, k)` loses its minus, and `rotate(x, abs(a))` loses the abs. Found by their maintainer by fuzzing. Still open, not reported to Intel. Intel repaired a sibling (abs as source modifier, commit dcb92cc, 25 Nov). That gate also fixes `rotate(abs(x), k)` on current master as a side effect, but it does not touch the rotate matcher or the negate case, so `rotate(-x, k)` stays wrong in today's source. See 2-FACT-CHECK.md for the full trail.

**Who is hit**: every chip from Ice Lake (2019) on. Verified in my own builds on Battlemage and Panther Lake, across packaged compilers 2.43.10, 2.43.11, 2.44.5, and a build from current master.
- `rotate(-x, k)` (negated value, 32 and 64 bit): wrong on every version, old packages and a build from current master (post-dcb92cc tip). My fix repairs it.
- `rotate(abs(x), k)` (absolute value): wrong up through 2.44.5; right on current master, where Intel's dcb92cc (25 Nov) gates abs-as-modifier. My fix also repairs it on older builds and keeps master right.
- `rotate(x, 32 - y)`: Ubuntu 24.04 package, Debian, conda. Newest Linux builds are right there by luck: they are built with a newer LLVM (a big public compiler kit inside), which rewrites this form before Intel's step sees it.

---

# B. Byte swap inside an `if` destroys data

What a programmer writes:

    if (data_has_other_byte_order) {
        a = swap bytes of a;
        b = swap bytes of b;
        c = swap bytes of c;
        d = swap bytes of d;
    }
    ... use a, b, c, d ...

What should come out: `AA BB CC DD` becomes `DD CC BB AA`.
What comes out:       `AA BB CC DD` becomes `DD CC CC DD`.

**Why, step by step**

1. Compiler has a step which decides who shares a register. Old `x` is not needed any more after swap. So old `x` and new `x` get same register. That saves space and is correct for normal instructions, because an instruction reads all its inputs before it writes.
2. But chip has no single "swap bytes" instruction. Another step writes it as four moves, one byte each.
3. Machine code, all in register r34:

       byte 3 := byte 0
       byte 0 := byte 3      <- old byte 3 is already gone
       byte 2 := byte 1
       byte 1 := byte 2      <- old byte 2 is already gone

4. Nobody kept old bytes aside. Half of number is lost.

**What was in engineer's head**

- Writer of byte swap function believed: "source and result are different registers".
- Writer of register sharing believed: "every operation reads everything before it writes".
- Each belief is fine alone. Together they destroy data.
- They knew this trap! In a neighbouring function (shuffle) a comment says result cannot be written right away "because it may overwrite `src` values". In byte swap function nobody thought of it.

**Where**: `EmitPass::emitLLVMbswap()` in `IGC/Compiler/CISACodeGen/EmitVISAPass.cpp`. Still so in today's source.

**Repair**: if both share a register, copy source aside first. Few lines, see `draft-fix/DRAFT-byte-swap.patch`.

**Who is hit**: every Intel graphics chip I could check, from Skylake (2015) to Panther Lake. Every compiler version I could check, from 2023 to December 2026, also normal package of Ubuntu 24.04. It does not matter how swap is written: with plain shifts, or with `as_uchar4(x).s3210`. 16-bit and 32-bit numbers. 64-bit is right.

**When exactly it strikes** (measured)

- An `if` which stays a real jump in machine code. That is so when four or more numbers are swapped in it (tried: 4, 8, 16), or when something else sits there too, like storing a value.
- Same number is used after that `if`, no matter which way program went.

**When it does not happen**

- No `if` around it.
- Only one, two or three numbers swapped and nothing else in that `if`: then compiler removes jump.
- Number is not used any more after that `if`.

**Real programs**: I sent kernels of real programs through Intel's compiler: 21 modules of hashcat (password tool) which swap bytes inside an `if` or belong to such code, darktable (photos), pyFAI and silx (X-ray science), ufo-filters (images). None is damaged. In hashcat, numbers are not used after that `if`. So: fault is certain and natural code triggers it, but I know no victim by name.

---

# C. Half of lanes take a value from a wrong lane

    x ^ sub_group_broadcast(x, 0)        x is a 64-bit number

**Broadcast**: all lanes take value of one chosen lane, here lane 0.

What comes out with 32 lanes: lanes 0 to 15 are right. Lanes 16 to 31 take value of lane 16 instead of lane 0.

**Why, step by step**

1. 32 lanes are too wide for one step here, so compiler splits work into two halves.
2. For second half it moves on in its source by 16 lanes. Correct for normal values.
3. It does not move on if value is "same for all lanes". It asks that about variable.
4. But variable is different in each lane. Only this *reading* of it is "one lane for all". Right question about wrong thing.

**Where**: `EmitBitwiseI64Halves()` and four sister functions in `EmitVISAPass.cpp`. Still so in today's source.

**Repair**: also ask how source is read. See `draft-fix/DRAFT-broadcast.patch`.

**Who is hit**: chips with wide registers: Ponte Vecchio (data centers), Lunar Lake, Battlemage, Panther Lake. 64-bit `and`, `or`, `xor` with a broadcast value. All versions I have which know these chips.

**Real programs**: I know none which does this.

---

# D. Minus sign gets lost

What a programmer writes (small numbers, like sound samples or color differences):

    if (c) {
        short q = (short)v;     // q is a 16-bit number
        v = -q;
        s = 1 - q;
    }

What comes out: `v = q` and `s = 1 + q`. **Both minus signs are gone.** No warning, no crash.

**Why, step by step**

1. Compiler's last stage makes `q` wider, puts it into a helper register, and uses that helper two times, each time with a
   minus sign on it. A minus sign on an input is free on these chips.
2. A cleanup step wants to remove that helper and read `v` directly. It cannot: `v` gets its new value in between.
3. So it does something smaller: "then I at least make that helper narrower". A small function rebuilds both inputs
   with a smaller number type.
4. It copies register and pattern of input. It does not copy minus sign.

**What was in engineer's head**

- Writer of this function believed: "I only change type of an input. Register and pattern is all there is."
- Everybody else believed: "minus sign lives on input, whoever touches an input takes care of it". Code right next to it does
  that with a special function (`mergeModifier`).

**Where**: `propagateType()` in `visa/Optimizer.cpp`, called from `localCopyPropagation()`. `visa` is last stage for everything this
compiler makes, also for graphics.

**Repair**: leave such a helper alone when a sign sits on it. One question more, see `draft-fix/DRAFT-lost-minus.patch`.

**When it strikes** (measured): 16-bit signed number, used in two places with a minus, inside an `if` that stays a real jump, and
old value sits in same place as new one. Also `y - q` instead of `-q`. Right: same thing without `if`, with 8-bit numbers, with
unsigned ones, with `abs`.

---

# E. Clustered reduction destroys values of sleeping lanes

**Clustered reduction**: lanes form little groups (2, 4 or 8), and each group adds up its values, or takes maximum, or xor.

    uint x = a[i];
    if (c[i] & 1)
        x = sub_group_clustered_reduce_xor(x, 2);
    r[i] = x;

Lanes which do not enter that `if` are asleep. Their `x` must stay as it is.

What comes out: **their `x` is overwritten too**, with result of their group.

**Why, step by step**

1. Old `x` and new `x` share a register. That saves space, and is fine as long as an instruction only writes lanes which are awake.
2. Inside a reduction compiler works with all lanes on purpose, sleeping ones included ("no mask"). It fills them with a harmless
   value before. A comment says so: "This guarantees to produce correct result even if not all lanes are active."
3. Its very last instruction writes final result, and it also has "no mask". So it writes into sleeping lanes.

**What was in engineer's head**

- Writer of reduction believed: "result of a sleeping lane is never read, so I may write anything there".
- Writer of register sharing believed: "sleeping lanes keep what they have".
- Same function has a second way for some number types, and that one does it right. New code for next chips
  (Xe3P, Nova Lake P) has same mistake again.

**Where**: `ReductionClusteredExpandHelper()` and `emitReductionClusteredInPlace()` in `EmitVISAPass.cpp`.

**Repair**: last instruction writes only lanes which are awake. See `draft-fix/DRAFT-clustered-reduction.patch`.

**Is it allowed to use it inside an `if`?** Yes. OpenCL: "These functions need not be encountered by all work items in a sub-group
executing the kernel", and result is taken over "all active work items". Other subgroup functions inside an `if` are right (15 tried).

---

# F. Swap red and blue of a pixel: colors get destroyed

A pixel often is a 32-bit number made of four bytes: red, green, blue, and how transparent it is. Some programs store red first, others blue
first. So "swap red and blue" is needed all the time.

    if (flag) {
        px = as_uint(as_uchar4(px).zyxw);    // swap red and blue
        count = 1;
    }

What comes out: blue is in both places, **red is lost**.

    mov  r11.0<4>:ub  r11.2<4;1,0>:ub        blue goes to where red was
    mov  r11.2<4>:ub  r11.0<4;1,0>:ub        "red" goes to where blue was, but blue is there now

**What was in engineer's head**: "an instruction reads its inputs before it writes its result, so input and result may share a register". True for one
instruction. This step makes several instructions, piece by piece.

Same belief as in B (byte swap), but another function: `EmitRepack4i8()`. Its neighbour `EmitPack4i8()` (makes a number from bytes of
different numbers) has it too. Example: `x = as_uint((uchar4)(q.x, p.x, q.y, p.y))` where `p` are bytes of old `x`.

**Who is hit**: Ubuntu graphics archive (2.43.10), Arch (2.44.5), Debian (2.40.14). Alder Lake, Meteor Lake, Arc A-series, Ponte Vecchio, Battlemage,
Panther Lake. Right: Ubuntu 24.04's normal old package, conda's build (older public compiler kit inside), and a build from current master (re-checked on Battlemage and Panther Lake — this form is fixed there; versions 2.43.10 and 2.44.5 still show it). The repair below still matters for those released versions.

**Repair**: if input and result share a register, read from a copy. `draft-fix/DRAFT-pieces-in-place.patch`. It repairs F and G together.

---

# G. Halves of a 64-bit number get mixed up

Same belief again, in newer code for big chips (64-byte registers).

    if (c) x = as_ulong(as_uint2(x).yx ^ as_uint2(key));     // swap halves, then xor with a key

    xor  r11.0<2>:d  r11.1<2;1,0>:d  r25        low half is written
    xor  r11.1<2>:d  r11.0<2;1,0>:d  r27        high half needs OLD low half, but gets new one

And in newest version (2.44) also this, which is how decompressors and random number generators take in new bits:

    for (...) x = (x << 32) | next;       comes out as      x = (next << 32) | next

**Where**: `EmitPackI64()`, `EmitPackI64Not()`, `EmitPackBfnI64()` (since 2.34), `EmitPackPair()` (since 2.44).

**Who is hit**: Ponte Vecchio, Battlemage, Panther Lake. Right: same thing without `if` or loop.

---

# H. Sign of a byte product is asked too late

    char q = x * 3;          // 8-bit signed number, wraps around when too big
    result = q / 4;

What comes out: wrong for every `x` whose product does not fit into 8 bits. Example: 50 times 3 is 150, as an 8-bit signed number that is -106.
Divided by 4: -26. Compiler's code gives -27. Same family: `p = x * y; if p < 0 ...` and `p == 0 ?` with 8-bit numbers.

    mul (lt)f0  r25:w  r18:b  3:w        multiply, and ask "is it negative?", all in 16 bits
    mov         r3:b   r25:b             only now cut to 8 bits

**Why, step by step**

1. A division by 4 needs to know if number is negative, so there is a compare.
2. A saving step sees: multiplication can answer that question on its way, for free. It removes compare and hangs question on multiplication. At
   this moment multiplication still has an 8-bit result, so this is right.
3. A later step sees: this chip cannot multiply into 8 bits. It makes result 16 bits wide and cuts it afterwards.
4. Question stays on multiplication. Now it is about 16-bit number.

**What was in engineer's head**: author of step 3 thought "I only move the cut a bit further down, value stays same". Question hanging on that instruction
was not on his mind. For next chips (after Xe3) Intel has written down a rule against exactly this in `canSupportCondMod()`. For all others it is missing.

**Repair**: do not hang a question on a multiplication with an 8-bit result. `draft-fix/DRAFT-byte-product-sign.patch`.

**Who is hit**: every chip with 32-byte registers: Skylake, Ice Lake, Tiger Lake, Alder Lake, Meteor Lake, Arc A-series. Every version, also Ubuntu 24.04's
normal package. Right: Ponte Vecchio, Battlemage, Lunar Lake, Panther Lake.

---

# I. Dot product reads a 16-bit input as if it were 32 bits

**Dot product of bytes**: takes four small numbers from each side, multiplies them one by one, adds everything up. Workhorse of AI programs. Chip has an
instruction for it (`dp4a`). Its input is a 32-bit register with four bytes in it, and register's type says if bytes are signed.

    r = dot_4x8packed_ss_int(a, b);      // b comes from an array of 16-bit numbers

    dp4a  r26:d  0  r21:d  r24:uw        third input is 16 bits wide and unsigned

Intel's own documentation (`documentation/visa/instructions/DP4A.md`) says: "Supported Types: D,UD", both are 32 bits. This form does not exist there. In my
model bytes lose their sign, so result is wrong. What a real chip does with it, nobody knows from documentation.

**What was in engineer's head**: a cleanup step thinks "a number may be read in its small original form, chip makes it wider by itself". True for numbers.
But this input is not a number, it is four bytes in a box.

**Repair**: do not read a smaller original here. `draft-fix/DRAFT-dot-product-input.patch`.

**Who is hit**: chips with this instruction, from Tiger Lake on. Seen with every compiler version (2.40 through a build from current master) on Tiger Lake, Rocket Lake, Alder Lake, Arc A-series (DG2), Meteor Lake and Arrow Lake, Ubuntu 24.04's normal package included. NOT on Battlemage, Lunar Lake or Panther Lake: those widen the 16-bit input to a 32-bit value first, so their `dp4a` third input is `:d`, in spec. Verified by disassembly on each listed chip; the affected ones emit `dp4a ... r24.0<2>:uw`.

---

# Small ones (do not report first)

- `add_sat(x, x)` with 64-bit numbers ("add, but stop at limit"): every negative number gives garbage, in builds with newest LLVM (Ubuntu graphics archive, Arch). Reason: step in `CustomSafeOptPass.cpp` turns "if first is false, do not look at second" into plain "and". Newer LLVM trusts that "and" too much.
- `mad_sat(x, 0, z)` with negative 64-bit x gives smallest number instead of z. Comes from a public helper library.
