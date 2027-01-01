#!/bin/bash
# build.sh <mesa source> <mesa build dir> <out dir> [program...]
# Links the test programs in this folder against the static libraries of a Mesa
# build. The Mesa tree itself stays untouched.
set -e
D=$(cd "$(dirname "$0")" && pwd); SRC=$(cd "$1" && pwd); B=$(cd "$2" && pwd); mkdir -p "$3"; O=$(cd "$3" && pwd); shift 3
P=${*:-"fuzz glsl t0"}
cd "$B"
LIBS="src/intel/compiler/jay/libintel_compiler_jay.a src/intel/compiler/brw/libintel_compiler.a src/intel/compiler/libintel_compiler_nir.a src/compiler/spirv/libvtn.a src/compiler/nir/libnir.a src/compiler/libcompiler.a src/intel/mda/libmda.a src/intel/dev/libintel_dev.a src/intel/common/libintel_common.a src/intel/compiler/gen/libintel_compiler_gen.a src/util/libmesa_util.a src/util/libmesa_util_clflush.a src/util/libmesa_util_clflushopt.a src/util/libmesa_util_simd.a src/util/blake3/libblake3.a src/c11/impl/libmesa_util_c11.a src/util/libxmlconfig.a"
[ -n "$NB" ] || timeout ${T:-110} ninja $LIBS > "$O/ninja.log" 2>&1 || { grep -E 'error:' "$O/ninja.log" | head; tail -2 "$O/ninja.log"; exit 1; }
ISL=$(ls src/intel/isl/*.a 2>/dev/null || true)
# same defines and include paths as the compiler itself
CMD=$(ninja -t commands src/intel/compiler/brw/libintel_compiler.a | grep -m1 -E '^[^ ]*(ccache )?c\+\+ .*brw_inst\.cpp')
FLAGS=$(python3 -I -c 'import shlex,sys; print(" ".join(shlex.quote(x) for x in shlex.split(sys.argv[1]) if x.startswith(("-D","-I"))))' "$CMD")
for p in $P; do
  ( eval c++ -std=c++17 -O2 -g -w -fpermissive -Wno-narrowing "$FLAGS" -I"$SRC/src" -I"$SRC/src/compiler" -Isrc/compiler/spirv -I"$SRC/src/compiler/nir" -Isrc/compiler/nir \
    -o "$O/$p" "$D/$p.cpp" -Wl,--start-group $LIBS $ISL -Wl,--end-group $(pkg-config --libs libdrm zlib libzstd expat 2>/dev/null) -pthread -lm $( [ $p = glsl ] && echo "-lSPIRV-Tools-opt -lSPIRV-Tools -lSPIRV-Tools-link") > "$O/$p.log" 2>&1 && echo "built $O/$p" || { grep -E ' error: |undefined reference' "$O/$p.log" | head -5 | cut -c1-240; echo "$p failed"; } ) &
done; wait
