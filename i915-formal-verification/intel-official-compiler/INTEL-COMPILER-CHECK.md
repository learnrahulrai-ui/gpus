# CHECK INTEL'S OFFICIAL COMPILER ON THIS LAPTOP: INSTRUCTIONS FOR AN AI AGENT

(Note for human: plain text, rename as you like. Give whole file to your agent
and say: "Read all of it, then do it step by step." It takes some minutes.)

Agent: "human" is person who gave you this file.


## 1. WHAT THIS IS ABOUT (explain it to human like this, they have zero working memory)

- **IGC** is Intel's official compiler for its graphics chips. It turns small
  programs written in OpenCL into machine code.
- 12 faults were found in it. Examples: "rotate bits to right" rotates them to
  left; swapping order of bytes of a number inside an `if` destroys half of it.
- They were found by reading machine code. Nobody has run them on a real chip
  yet. That is your job, plus saving proof.
- You do not search for more, you repair nothing, you report nothing.


## 2. RULES

1. No "sudo" by yourself. Print command, human runs it.
2. Do not replace graphics driver. Packages in STEP 2 only add OpenCL parts.
3. Work only inside ~/igc-check.
4. Nothing leaves laptop: no upload, no bug report, no post, no email.
5. Never change test program to "make it work". If something is strange, show it.
6. Report what you saw, also if it is not what this file predicts.
7. Talk to human in short points and plain words, no analogies.


## 3. STEPS

### STEP 1. Look

    mkdir -p ~/igc-check && cd ~/igc-check
    lspci -nn | grep -i 'vga\|display\|3d'; grep -m1 'model name' /proc/cpuinfo; uname -r; cat /etc/os-release | head -2

Is there an Intel graphics chip? If yes: do all steps. If no: STEP 5 still works
(it needs no chip), skip STEP 4.

### STEP 2. Packages (human runs it; Ubuntu, Debian)

    sudo apt install gcc intel-opencl-icd intel-ocloc ocl-icd-opencl-dev clinfo

If human already installed Intel's packages from "ppa:kobuk-team/intel-graphics"
or from Intel, keep them. Lunar Lake, Battlemage and Panther Lake are too new for
Ubuntu 24.04's normal package: there human needs that archive
(sudo add-apt-repository ppa:kobuk-team/intel-graphics). Then write down versions:

    dpkg -l | grep -i 'intel-opencl-icd\|libigc\|intel-ocloc' | awk '{print $2, $3}'
    clinfo -l

### STEP 3. Unpack

    sed -n '/^-----BEGIN IGCCHECK-----$/,/^-----END IGCCHECK-----$/p' THIS_FILE | sed '1d;$d' | base64 -d > igc.tgz
    sha256sum igc.tgz

Expected:

    7bd39e4f3e10beea04f0d139dcb653fd3dfcf795f9f2272d31e55b3f0ea541dc

Differs: STOP, ask human for file itself.

    tar -xzf igc.tgz && ls && gcc -O2 -o igc-check igc-check.c -lOpenCL

Read igc-check.c first. It is short: it runs each small kernel and compares
every number with one calculated by processor.

### STEP 4. Run on real chip

    ./igc-check | tee result.txt
    ./igc-check | tee result-again.txt

User needs access to /dev/dri/renderD128 (group "render"). No device listed: show
"clinfo" output to human and STOP.

What is predicted (from machine code, before any chip was tried):

| test | what | prediction |
|---|---|---|
| S1 S2 S3 S4 | byte swap inside "if" (S4: four numbers, most natural form) | WRONG on every Intel chip, every version |
| S-control | byte swap without "if" | right |
| R3 R4 | rotate a negated or absolute value, 32 bit | WRONG, Ice Lake (2019) and newer |
| R5 | rotate a negated value, 64 bit | WRONG only on Lunar Lake, Battlemage, Panther Lake; right elsewhere |
| R1 R2 | rotate right by y (R1 is written like in XMRig, a well-known program) | WRONG with Ubuntu 24.04 stock package; right with package from "kobuk" archive |
| R-control | plain rotate | right |
| B1 B2 | and / xor with broadcast, 32 lanes | WRONG only on Lunar Lake, Battlemage, Panther Lake; right elsewhere; right with 16 lanes |
| B-control | plus with broadcast | right |
| M1 M2 | minus of a 16-bit number inside "if" gets lost | WRONG on every Intel chip, every version |
| M-control | same without "if" | right |
| C1 | clustered reduction inside "if" writes into sleeping lanes | WRONG on every Intel chip, every version |
| C-control | same without "if" | right |
| P1 | swap red and blue of a pixel inside "if" | WRONG with newer versions, right with Ubuntu 24.04 stock |
| P-control | same without "if" | right |
| H1 | swap halves of a 64-bit number and xor, inside "if" | WRONG with 2.34 and newer on Battlemage, Lunar Lake, Panther Lake. Right on older chips |
| H2 | shift in 32 bits in a loop | WRONG with 2.44 and newer on same chips |
| H-control | same as H1 without "if" | right |
| K1 K2 | sign, or zero, of an 8-bit product | WRONG on Skylake to Meteor Lake and Arc A-series, every version. Right on Battlemage and newer |
| K-control | same with 16-bit numbers | right |
| D1 | dot product of bytes with a 16-bit input | WRONG in my model on Arc A-series, Alder Lake, Meteor Lake. A real chip may do something else |
| D-control | same, cut out of a 32-bit number | right |
| L1 | 1 byte of the number of lane 4 | WRONG with 2.40 and newer (package from "kobuk" archive), every chip; right with Ubuntu 24.04 stock package |
| L2 | 64-bit minus with the number of lane 0 | WRONG on Ice Lake (2019) up to Arrow Lake and Arc A-series, every version, also Ubuntu 24.04 stock. Right on Skylake to Comet Lake, Lunar Lake and newer |
| L3 | 4 bytes of lane 4 times 4 own bytes, as in 8-bit AI matrices (Intel's OpenVINO does this) | same as L1 |
| L-control | same as L1, compiler cannot know lane number | right |
| Q1 | 4 numbers of 32 bits looked at as 2 of 64 bits, only upper one is used | WRONG with 2.44.0 to 2.44.6 on Lunar Lake, Battlemage, Panther Lake. Right with 2.43 and older, and on older chips |
| Q2 | 64-bit number stored in .z and .w of a picture element | same as Q1. Number is garbage, may differ from run to run |
| Q-control | same as Q1, lower one is used | right |
| A1 | add with limit, x and x | WRONG with package from "kobuk" archive, right with stock package |

A processor device ("cpu-...") must be right everywhere. If a control test is
wrong: STOP, show it, then something else is going on.

### STEP 5. Proof without a chip (Intel's own tool, works on any computer)

    for c in tgllp adlp dg2; do for k in swap swap4 rotate minus clustered redblue halves bytesign dot lane-byte lane-minus lane-dot; do
      mkdir -p dump-$c-$k
      IGC_ShaderDumpEnable=1 IGC_DumpToCustomDir=$PWD/dump-$c-$k ocloc compile -file $k.cl -device $c -options -cl-std=CL3.0 -out_dir out-$c-$k
    done; done
    grep -hE ':ub +r[0-9.]+<4;1,0>:ub' dump-*-swap*/*.asm
    grep -hE 'rol ' dump-*-rotate/*.visaasm dump-*-rotate/*.asm

(tgllp = Tiger Lake, adlp = Alder Lake, dg2 = Arc A series.)
First grep: lines like  mov r16.3 <- r16.0  and then  mov r16.0 <- r16.3 , same
register number on both sides: data is lost.
    grep -hE '1:w +\(-\)V' dump-*-minus/*.visaasm; grep -hE 'add .* 1:w' dump-*-minus/*.asm
    grep -hE '^\(W\) +xor .*<2;2,0>' dump-*-clustered/*.asm
    grep -hE 'mul .*\(lt\)f' dump-*-bytesign/*.asm; grep -hE 'dp4a' dump-*-dot/*.asm
Second grep (stock package): in-between text has "(-)" in front of last name,
final machine code has no minus.
Third grep: same thing for "1 - q": "(-)" in in-between text, no minus in final code.
Fourth: "(W)" means "written in all lanes, also sleeping ones". It must not be there.
Fifth: "(lt)" is question "is it negative?". It must not sit on a multiplication with a 16-bit (":w") result when program means 8 bits.
Last: third input of "dp4a" must be ":d" or ":ud". ":uw" is not allowed there (Intel: documentation/visa/instructions/DP4A.md).

For lost lane number (L1, L2, L3):

    grep -hE 'subb' dump-*-lane-minus/*.visaasm
    grep -hE ':ub' dump-*-lane-byte/*.asm

First: both numbers which are subtracted have "<1;1,0>" at their end. That means:
every lane takes its own. Number of lane 0 would need "<0;1,0>". Second (only with
newer packages): "r11.1<0;1,0>:ub" is byte 1 of lane 0. Lane 4 would be "r11.17".

### STEP 6. Write RESULT.md

    1. processor, graphics chip with ID, kernel, system, package versions
    2. table: test, lanes, predicted, measured
    3. for R1 (or R3), S4 and L2: one example line with input, right value, chip's value
    4. lines from STEP 5
    5. what is NOT as predicted
    6. commands used, what was not done

First line for human: "Yes, real chip gives wrong numbers in tests ..." or
"No, all right." Then stop.


## 4. PACKED FILES (do not edit)

-----BEGIN IGCCHECK-----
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
CAQCgUAgEAgEAoFAIBAIBG8E/wCrw8ClAKAAAA==
-----END IGCCHECK-----
