#!/bin/bash
# gldir.sh <build dir> <platform> <debug flags> <out dir> <shader-db sub directory>
S=S/; B=$1; P=$2; D=$3; O=$4; d=$5; n=$(echo $d | tr '/' '_'); mkdir -p $O
printf '{ "file_format_version" : "1.0.0", "ICD" : { "library_path" : "%s" } }\n' "$B/src/egl/libEGL_mesa.so.0" > $O/egl.json
export LD_LIBRARY_PATH=$B/src/egl:$B/src/gbm:$B/src/gallium/targets/dri GBM_BACKENDS_PATH=$B/src/gbm/backends/dri LIBGL_DRIVERS_PATH=$B/src/gallium/targets/dri __EGL_VENDOR_LIBRARY_FILENAMES=$O/egl.json MESA_SHADER_CACHE_DISABLE=1 INTEL_STUB_GPU_PLATFORM=$P INTEL_DEBUG=$D
cd $S/mesa/shader-db; LD_PRELOAD=$B/src/intel/tools/libintel_noop_drm_shim.so timeout 110 ./run -j 1 shaders/$d 2>&1 >/dev/null | python3 -I $S/mesa/tools/split.py $O $n
