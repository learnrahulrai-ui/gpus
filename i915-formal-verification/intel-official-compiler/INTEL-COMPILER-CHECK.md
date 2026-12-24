# CHECK INTEL'S OFFICIAL COMPILER ON THIS LAPTOP: INSTRUCTIONS FOR AN AI AGENT

(Note for human: plain text, rename as you like. Give whole file to your agent
and say: "Read all of it, then do it step by step." It takes some minutes.)

Agent: "human" is person who gave you this file.


## 1. WHAT THIS IS ABOUT (explain it to human like this, they have zero working memory)

- **IGC** is Intel's official compiler for its graphics chips. It turns small
  programs written in OpenCL into machine code.
- Seven faults were found in it. Examples: "rotate bits to right" rotates them to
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

    3835c09fd53b88361f4a854b24d0086fffac204119070f3c279a8157bcd5638a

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
| A1 | add with limit, x and x | WRONG with package from "kobuk" archive, right with stock package |

A processor device ("cpu-...") must be right everywhere. If a control test is
wrong: STOP, show it, then something else is going on.

### STEP 5. Proof without a chip (Intel's own tool, works on any computer)

    for c in tgllp adlp dg2; do for k in swap swap4 rotate minus clustered redblue halves; do
      mkdir -p dump-$c-$k
      IGC_ShaderDumpEnable=1 IGC_DumpToCustomDir=$PWD/dump-$c-$k ocloc compile -file $k.cl -device $c -out_dir out-$c-$k
    done; done
    grep -hE ':ub +r[0-9.]+<4;1,0>:ub' dump-*-swap*/*.asm
    grep -hE 'rol ' dump-*-rotate/*.visaasm dump-*-rotate/*.asm

(tgllp = Tiger Lake, adlp = Alder Lake, dg2 = Arc A series.)
First grep: lines like  mov r16.3 <- r16.0  and then  mov r16.0 <- r16.3 , same
register number on both sides: data is lost.
    grep -hE '1:w +\(-\)V' dump-*-minus/*.visaasm; grep -hE 'add .* 1:w' dump-*-minus/*.asm
    grep -hE '^\(W\) +xor .*<2;2,0>' dump-*-clustered/*.asm
Second grep (stock package): in-between text has "(-)" in front of last name,
final machine code has no minus.
Third grep: same thing for "1 - q": "(-)" in in-between text, no minus in final code.
Last grep: "(W)" means "written in all lanes, also sleeping ones". It must not be there.

### STEP 6. Write RESULT.md

    1. processor, graphics chip with ID, kernel, system, package versions
    2. table: test, lanes, predicted, measured
    3. for R1 (or R3) and S4: one example line with input, right value, chip's value
    4. lines from STEP 5
    5. what is NOT as predicted
    6. commands used, what was not done

First line for human: "Yes, real chip gives wrong numbers in tests ..." or
"No, all right." Then stop.


## 4. PACKED FILES (do not edit)

-----BEGIN IGCCHECK-----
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
lKUsZSlLWcpSlrKUpSxl+f9T/g80QrWdAHgAAA==
-----END IGCCHECK-----
