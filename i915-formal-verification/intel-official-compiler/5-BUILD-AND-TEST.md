# Build Intel's compiler from source, untouched and repaired, and run checks

State on 24 December 2026. This is exactly how I built IGC in cloud (no Intel GPU) and showed: untouched it fails my checks, with my repairs it passes.

## Words first

- **IGC**: Intel's official graphics compiler. Turns OpenCL/SYCL into machine code of Intel's chip. Lives inside Intel's driver.
- **LLVM**: a big public compiler kit IGC is built on. Intel calls LLVM 17 its production version.
- **ocloc**: Intel's command-line front for IGC. A ready-made `ocloc` loads `libigc` beside it; swap that library to swap compiler.

## Sources (24 December, today's master)

    git clone https://github.com/intel/intel-graphics-compiler    # master f690610e1848
    git clone https://github.com/KhronosGroup/SPIRV-Headers
    git clone https://github.com/KhronosGroup/SPIRV-Tools
    git clone https://github.com/intel/vc-intrinsics
    git clone https://github.com/KhronosGroup/OpenCL-Docs

## LLVM 17 and tools (Ubuntu 24.04)

    apt-get install -y llvm-17-dev liblld-17-dev lld-17 libclang-17-dev clang-17 \
      libopencl-clang-17-dev libllvmspirvlib-17-dev llvm-spirv-17 spirv-tools \
      spirv-headers cmake ninja-build bison flex python3-mako python3-yaml zlib1g-dev

## Configure and build

    mkdir build17 && cd build17
    cmake -G Ninja ../intel-graphics-compiler -DCMAKE_BUILD_TYPE=Release \
      -DIGC_OPTION__LLVM_PREFERRED_VERSION=17.0.6 -DIGC_OPTION__LLVM_MODE=Prebuilds \
      -DIGC_OPTION__SPIRV_TRANSLATOR_MODE=Prebuilds -DIGC_BUILD__VC_ENABLED=OFF \
      -DIGC_OPTION__LINK_KHRONOS_SPIRV_TRANSLATOR=ON -DCMAKE_PREFIX_PATH=/usr/lib/llvm-17 \
      -DLLVM_ROOT=/usr/lib/llvm-17 -DPYTHON_EXECUTABLE=/usr/bin/python3 -Wno-dev
    ninja -j4 -k 20     # about 1558 steps; libigc.so is around 860 MB

Vector compiler (a separate part) is left out (`VC_ENABLED=OFF`); it is not needed for OpenCL here.

## If your LLVM 17 packages are a little behind Intel's prebuilts

Two lines may not build, because Ubuntu's LLVM 17 and SPIR-V translator are a touch older than Intel expects. Neither is about code generation:

1. `IGC/AdaptorOCL/dllInterfaceCompute.cpp`: `Opts.setErrorHandlingKind(...)` — about error messages. Comment it out, or build a matching `SPIRV-LLVM-Translator` (branch `llvm_release_170`) and point at it.
2. `IGC/Compiler/CustomSafeOptPass.cpp`: add `#include <llvm/Support/KnownBits.h>` near the other llvm headers.

## Run the check program on both builds

Put your fresh `libigc.so.*` in two folders, `lib-untouched` and `lib-repaired` (apply the 8 patches in `draft-fix/` for the second, rebuild, copy). Then run a stock `ocloc` with each library in front on `LD_LIBRARY_PATH`:

    LD_LIBRARY_PATH=lib-untouched:<stock ocloc libs> ocloc compile -file check/minus.cl -device bmg ...

- `check/igc-check.c` runs every check kernel on a real Intel GPU and says right/wrong per bug.
- To run without a GPU, feed final machine code to the model in `../tools/gpu-core-model/` (see `../tools/intel-compiler-fuzzer/`).

Result I got: untouched today's master fails rotate, byte swap, lost minus, clustered reduction, 64-bit halves, byte-product sign, dot product; with the 8 patches, every check passes, on Battlemage, Panther Lake and Arc A-series. Random testing on the repaired build found no broad wrong answer on 24 December. Correction of 25 December: of 142 wrong-answer finds of the night runs, 23 still fail with all drafts; they are not examined yet (`tools/intel-compiler-fuzzer/finds-2026-12-24/TABLE.txt`). The local build workarounds are in `draft-fix/LOCAL-BUILD-ONLY-ubuntu-llvm17.diff`.

`../tools/get-downloads.sh` fetches these sources and ready-made compiler packages again in the same versions.
