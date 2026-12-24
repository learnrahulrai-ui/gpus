# CHECK A REAL INTEL GRAPHICS CHIP: INSTRUCTIONS FOR AN AI AGENT

(Note for human: plain text, rename as you like. Give whole file to your agent
and say: "Read all of it, then do it step by step." It takes some minutes.)

Agent: "human" is person who gave you this file.


## 1. WHAT THIS IS ABOUT (human has zero working memory, explain it to them like this)

- A **shader** is a small program that runs on a graphics chip.
- **Mesa** is open graphics driver of Linux. It translates shaders into machine
  code of chip. For Intel chips it has two translators (compilers): an old one
  ("brw") and, since Mesa 26.3, a new one ("Jay") for newest chips (Lunar Lake,
  Battlemage, Panther Lake).
- Faults were found in both: some small, legal shaders get machine code that
  calculates wrong answers. This was shown in machine code of released drivers
  and in a self-written model of chip. It was NEVER shown on a real chip,
  because no chip was available.
- Your job: run ready made tests on human's laptop and collect proof. You do not
  search, you do not repair, you do not report anything to anybody.


## 2. RULES

1. No "sudo" by yourself. Print command, human runs it.
2. Install or replace no graphics driver. Change no system setting.
3. Work only inside ~/chip-check.
4. Nothing leaves laptop: no upload, no bug report, no post, no email.
5. Mesa's own rules: bug reports and patches must be written by human in own
   words, and human must say that AI helped. So you never write a report text
   for them. You collect facts.
6. Never change test program to "make it work". If something looks strange,
   show it.
7. Report what you saw, also if it is not what this file predicts. A "right"
   where "WRONG" was predicted is important news.
8. Talk to human in short points and plain words, no analogies.


## 3. STEPS

### STEP 1. Is there an Intel chip?

    mkdir -p ~/chip-check && cd ~/chip-check
    lspci -nn | grep -i 'vga\|display\|3d'
    ls -l /dev/dri/ ; id
    grep -m1 'model name' /proc/cpuinfo ; uname -r

No line with "Intel" in first output: STOP. Tell human: "This laptop has no
Intel graphics, test makes no sense here."
Your user must be allowed to open /dev/dri/renderD128 (group "render" or an
access list). If not, STOP and tell human.

### STEP 2. Packages

Print this for human (Ubuntu, Debian; other systems: same things):

    sudo apt install gcc libvulkan-dev mesa-vulkan-drivers vulkan-tools

Then:

    vulkaninfo --summary 2>/dev/null | grep -i 'deviceName\|driverInfo\|apiVersion'

Write down driver version. It must say "Mesa".

### STEP 3. Unpack

Test program is packed at end of this file. Find this file on disk, then:

    sed -n '/^-----BEGIN CHIPCHECK-----$/,/^-----END CHIPCHECK-----$/p' THIS_FILE | sed '1d;$d' | base64 -d > chip.tgz
    sha256sum chip.tgz

Expected:

    fa7b91abbd343d8f26b093fc47db6d76b50f1f4064dfd3ce2c2dc1cc84750746

Differs: STOP, ask human for file itself.

    tar -xzf chip.tgz && ls
    gcc -O2 -o check check.c -lvulkan -lm

Read check.c. It is short: it gives each shader random input, runs it, and
compares each output word with an answer calculated by processor.

### STEP 4. Run

    ./check --runs 2000 2>&1 | tee result-1.txt
    ./check --runs 2000 --seed 77 2>&1 | tee result-2.txt

- Device "llvmpipe" is processor itself, pretending to be a graphics chip. All
  its tests must say "right". If not, STOP: then test is broken, not chip.
- "A-control", "B-control", "F-control" ask for same result in another way. They
  must be "right" on Intel too. That proves: chip can do it, translation is
  wrong.
- Column "lanes": "driver" means driver chose width; 8, 16, 32 are forced widths.

### STEP 5. Compare with prediction

This table was made by reading machine code, before any chip was tried:

| test | Mesa 25.2 (Ubuntu 24.04), every Intel chip | Mesa 26.3, chips from Skylake to Arrow Lake, Arc Alchemist | Mesa 26.3, Lunar Lake, Battlemage, Panther Lake |
|---|---|---|---|
| A  | WRONG (right with 8 lanes) | WRONG (right with 8 lanes) | right |
| B  | WRONG | WRONG | right |
| C  | right | WRONG with 8 and 16 lanes | right |
| D  | WRONG with 32 lanes, unsure with 16 | same | right |
| F  | right | right | WRONG |
| G  | right | right | WRONG |
| H1 H2 H3 | right | right | depends on timing, may be right |
| H4 | right | right | WRONG expected |
| J1 J2 | right | right | WRONG |
| all "-control" | right | right | right |

Other Mesa versions were not checked. Make own table: predicted, measured.

### STEP 6. Save machine code as proof

For each test that was WRONG (example A):

    INTEL_DEBUG=cs MESA_SHADER_CACHE_DISABLE=true ./check --device Intel --only A --runs 20 > code-A.txt 2>&1

File must contain "SIMD" listings with instructions. Keep it.

Only on Lunar Lake, Battlemage, Panther Lake with Mesa 26.3 or newer, run old
compiler on same chip as comparison:

    INTEL_DEBUG=no-jay MESA_SHADER_CACHE_DISABLE=true ./check --runs 2000 2>&1 | tee result-old-compiler.txt

### STEP 7. Browser proof (nice picture for a report)

Open gpu-check.html (it was unpacked with program) in Chrome or Firefox. Line
"Graphics:" must say Intel and Mesa. Ask human to take a screenshot. Red means:
wrong pixels.

### STEP 8. Is newest Mesa still affected? (optional, ask human first)

Nothing gets installed, everything stays in ~/chip-check. Needs about 5 GB disk
and half an hour. Human runs:

    sudo apt install ninja-build pkg-config bison flex g++ python3-venv libdrm-dev \
      zlib1g-dev libexpat1-dev libelf-dev glslang-tools spirv-tools llvm-18-dev \
      libclang-18-dev libclang-cpp18-dev libclc-18-dev libllvmspirvlib-18-dev \
      libpolly-18-dev clang-18

(18 is version of Ubuntu 24.04. Other systems: take newest one there.) Then you:

    cd ~/chip-check && python3 -m venv py && . py/bin/activate && pip install meson mako pyyaml packaging
    git clone --depth 1 https://gitlab.freedesktop.org/mesa/mesa.git && cd mesa
    git log -1 --format='%H %cd'
    meson setup build -Dbuildtype=release -Db_ndebug=true -Dvulkan-drivers=intel \
      -Dgallium-drivers= -Dplatforms= -Dglx=disabled -Degl=disabled -Dgbm=disabled \
      -Dopengl=false -Dgles1=disabled -Dgles2=disabled -Dllvm=enabled -Dvideo-codecs=
    ninja -C build src/intel/vulkan/libvulkan_intel.so src/intel/vulkan/intel_devenv_icd.x86_64.json
    cd ~/chip-check
    VK_DRIVER_FILES=~/chip-check/mesa/build/src/intel/vulkan/intel_devenv_icd.x86_64.json ./check --runs 2000 2>&1 | tee result-newest-mesa.txt

"driver" line must now show newest version. Read AGENTS.md in that Mesa folder:
its rules bind you.

### STEP 9. Write RESULT.md

    1. laptop: processor, graphics chip with ID, kernel, Mesa version, system
    2. table: test, lanes, predicted, measured (runs wrong of runs done)
    3. for each WRONG test: one example line from output, name of code-X.txt
    4. what is NOT as predicted
    5. commands you used, exactly
    6. what you did not do

First line for human: "Yes, chip gives wrong answers in tests ..." or "No, all
right." Then human sends RESULT.md and result files to person or AI which
prepares report with them. Stop here.


## 4. PACKED TEST PROGRAM (do not edit)

-----BEGIN CHIPCHECK-----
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
-----END CHIPCHECK-----
