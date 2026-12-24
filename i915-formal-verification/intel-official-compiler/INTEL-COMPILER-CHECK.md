# CHECK INTEL'S OFFICIAL COMPILER ON THIS LAPTOP: INSTRUCTIONS FOR AN AI AGENT

(Note for human: plain text, rename as you like. Give whole file to your agent
and say: "Read all of it, then do it step by step." It takes some minutes.)

Agent: "human" is person who gave you this file.


## 1. WHAT THIS IS ABOUT (explain it to human like this, they have zero working memory)

- **IGC** is Intel's official compiler for its graphics chips. It turns small
  programs written in OpenCL into machine code.
- Five faults were found in it. Examples: "rotate bits to right" rotates them to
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

    1e2599329115a6aeaee3fb7950b5793c41bfab7b4b84a9ee2fc85459ea319fdf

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
| A1 | add with limit, x and x | WRONG with package from "kobuk" archive, right with stock package |

A processor device ("cpu-...") must be right everywhere. If a control test is
wrong: STOP, show it, then something else is going on.

### STEP 5. Proof without a chip (Intel's own tool, works on any computer)

    for c in tgllp adlp dg2; do for k in swap swap4 rotate minus clustered; do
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
d3HZ/vuGX182bP+brrH4/m+t1qjrs/d/jeX93+/TFmXRdJBtzSbRBO0VOTT1o5l+LIq3RVk1jtNs
zKstzKZXsqCQXw3JKkC6rDeWLxKMv3SJYFx6gWAsLg9kPjPm2XgvW5bcZsSB4x/IuaH9N76xA7jD
/nV8nrX/ra2l/X+P9nydKZ64Nu1YicWurJjf8+Ff58PIwU999JEeL0rTbQaozJ1Ymb30gzd+VBV/
S2YqumWGikNlpirggEFbudM94aejKc8TpkmFPxIXJnJhEhd3uyS8J1K4JbxR4QVU7/fEI36Vu+TX
MUTXuORXMkS3XjixLywPDRGTwKzcHfUyUC8H2RnIzkFOBnK0wmkBw9xtWS3+TESibyv6Bvbtol/H
voNujn8t/7YO4K74Xzfm4v8mTF/a/3doXyv+3zPeiwib3SYRF9Dxck2P3zhm+OFh7iJNT9nmLspH
ZzMI6aaBKEgcL3LtRFxC/GHi9tdq+TWQb+gC7rT/zea0/es1w6gt7f97tMcc16/c+xtD3dDuCOL8
BN6aPZJ/oD+x+P3tsttN3MdAavEDJfUPaHS766/N/8H+5/79b6O2zP+/S1tgm6Xhn4B2Dpwp/h9U
+2dXo6ZKf3uu9C+5MCdGxH2z6Yqe7gDOlfQ3S+svb/kFtL8w/m8am3Pxv9Fc2v/3aJBt041KfpmS
LhJaAQsdB+rP4mql4vWVFhuLf0Mtzgf4K8OU/p2NNcH7pB5dFIE8/N4Zgt68K0NYUIXYj6xCyk8d
c9cjnTnecVNzzG9q/qBnh8u2bMu2bMu2bMu2bMu2bMv2/9X+AzMmXU4AUAAA
-----END IGCCHECK-----
