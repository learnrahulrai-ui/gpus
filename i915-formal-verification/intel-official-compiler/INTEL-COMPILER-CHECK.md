# CHECK INTEL'S OFFICIAL COMPILER ON THIS LAPTOP: INSTRUCTIONS FOR AN AI AGENT

(Note for human: plain text, rename as you like. Give whole file to your agent
and say: "Read all of it, then do it step by step." It takes some minutes.)

Agent: "human" is person who gave you this file.


## 1. WHAT THIS IS ABOUT (explain it to human like this, they have zero working memory)

- **IGC** is Intel's official compiler for its graphics chips. It turns small
  programs written in OpenCL into machine code.
- Three faults were found in it. Examples: "rotate bits to right" rotates them to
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

    68835c1dbe612a119d9fb80fd7e3657804c5a3073568501f1c6d6292a6eb8ee5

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
| A1 | add with limit, x and x | WRONG with package from "kobuk" archive, right with stock package |

A processor device ("cpu-...") must be right everywhere. If a control test is
wrong: STOP, show it, then something else is going on.

### STEP 5. Proof without a chip (Intel's own tool, works on any computer)

    for c in tgllp adlp dg2; do for k in swap swap4 rotate; do
      mkdir -p dump-$c-$k
      IGC_ShaderDumpEnable=1 IGC_DumpToCustomDir=$PWD/dump-$c-$k ocloc compile -file $k.cl -device $c -out_dir out-$c-$k
    done; done
    grep -hE ':ub +r[0-9.]+<4;1,0>:ub' dump-*-swap*/*.asm
    grep -hE 'rol ' dump-*-rotate/*.visaasm dump-*-rotate/*.asm

(tgllp = Tiger Lake, adlp = Alder Lake, dg2 = Arc A series.)
First grep: lines like  mov r16.3 <- r16.0  and then  mov r16.0 <- r16.3 , same
register number on both sides: data is lost.
Second grep (stock package): in-between text has "(-)" in front of last name,
final machine code has no minus.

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
-----END IGCCHECK-----
