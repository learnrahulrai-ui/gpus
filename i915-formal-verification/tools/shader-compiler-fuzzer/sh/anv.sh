#!/bin/bash
# anv.sh <platform> <spv> [vk options]: real Intel Vulkan driver, no GPU behind it; prints machine code
S=S/; B=$S/mesa/build-full; p=$1; f=$2; shift 2
VK_DRIVER_FILES=$B/src/intel/vulkan/intel_devenv_icd.x86_64.json MESA_SHADER_CACHE_DISABLE=1 INTEL_DEBUG=${DBG:-cs} INTEL_STUB_GPU_PLATFORM=$p LD_PRELOAD=$B/src/intel/tools/libintel_noop_drm_shim.so timeout 60 $S/mesa/bin-stock/vk "$@" $f
