# CHECK INTEL'S OFFICIAL COMPILER ON THIS LAPTOP: INSTRUCTIONS FOR AN AI AGENT

(Note for human: plain text, rename as you like. Give whole file to your agent
and say: "Read all of it, then do it step by step." It takes some minutes.)

Agent: "human" is person who gave you this file.


## 1. WHAT THIS IS ABOUT (explain it to human like this, they have zero working memory)

- **IGC** is Intel's official compiler for its graphics chips. It turns small
  programs written in OpenCL into machine code.
- Nine faults were found in it. Examples: "rotate bits to right" rotates them to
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

    4fb68d0d392c6b885a5e67022b9e1562d9f544e13bb80f69913a07e82e8b4e1c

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
| R3 | rotate a negated value, 32 bit | WRONG on every version, Ice Lake (2019) and newer |
| R4 | rotate an absolute value, 32 bit | WRONG up to 2.44.5, Ice Lake (2019) and newer; right in builds which have Intel's commit dcb92cc (16 December) |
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
| A1 | add with limit, x and x | WRONG with package from "kobuk" archive, right with stock package |

A processor device ("cpu-...") must be right everywhere. If a control test is
wrong: STOP, show it, then something else is going on.

### STEP 5. Proof without a chip (Intel's own tool, works on any computer)

    for c in tgllp adlp dg2; do for k in swap swap4 rotate minus clustered redblue halves bytesign dot; do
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
/h+fI5EhAHgAAA==
-----END IGCCHECK-----
