#!/bin/bash
# rp.sh <build dir> <platform> <recipe> <out dir>: replay with 4 workers
S=S/; B=$1; mkdir -p $4
for i in 0 1 2 3; do VK_DRIVER_FILES=$B/src/intel/vulkan/intel_devenv_icd.x86_64.json MESA_SHADER_CACHE_DISABLE=1 INTEL_DEBUG=${DBG:-} INTEL_STUB_GPU_PLATFORM=$2 LD_PRELOAD=$B/src/intel/tools/libintel_noop_drm_shim.so $S/mesa/bin-stock/replay $3 $4 $i 4 > $4/log.$i 2>&1 & done; wait; cat $4/log.? | grep '^pipelines' | awk '{o+=$3; f+=$5} END {print "ok",o,"failed",f}'; cat $4/log.? | grep -v '^pipelines' | sort | uniq -c | sort -rn | head -${5:-3} | cut -c1-200
