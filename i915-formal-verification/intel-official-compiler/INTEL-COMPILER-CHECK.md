# CHECK INTEL'S OFFICIAL COMPILER ON THIS LAPTOP: INSTRUCTIONS FOR AN AI AGENT

(Note for human: plain text, rename as you like. Give whole file to your agent
and say: "Read all of it, then do it step by step." It takes some minutes.)

Agent: "human" is person who gave you this file.


## 1. WHAT THIS IS ABOUT (explain it to human like this, they have zero working memory)

- **IGC** is Intel's official compiler for its graphics chips. It turns small
  programs written in OpenCL into machine code.
- 11 faults were found in it. Examples: "rotate bits to right" rotates them to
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

    12144f044c5b92a4b34d4775f374bc0be5686d9ea465a8d32b88226574aed8e0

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
-----END IGCCHECK-----
