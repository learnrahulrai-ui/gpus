#!/bin/bash
# tovk.sh name: buffer_reference version -> storage buffer version (name_vk.comp/.spv)
f=$1; sed -e '/buffer_reference/d' -e '/^In  data/d' -e '/^Out res/d' -e '/^layout(local_size/a layout(set = 0, binding = 0, std430) readonly buffer In { uint v[]; } data;\nlayout(set = 0, binding = 1, std430) buffer Out { uint v[]; } res;' $f.comp > ${f}_vk.comp; glslangValidator -V --target-env vulkan1.3 -o ${f}_vk.spv ${f}_vk.comp | grep -i error
