#!/usr/bin/env bash
# Runs driver's own xe_pagefault.c on real workqueues of a User Mode Linux
# kernel. No GPU, no root. Usage: test/run.sh /path/to/clean/kernel/tree
# Tree: https://gitlab.freedesktop.org/drm/xe/kernel.git, branch drm-xe-next
# (checked with 98209c0af1b6). Tree gets a new folder and two added lines.
# To test another version of fix: PATCH=/path/to/that.patch test/run.sh ...
set -euo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd); T=$(cd "$1" && pwd); O=${2:-$T/../um-build}
X=$T/drivers/gpu/drm/xe; H=$T/drivers/gpu/drm/xe_pf_harness
rm -rf "$H"; mkdir -p "$H"/{orig,fixed}/stub "$O"; O=$(cd "$O" && pwd)
cp "$HERE/pf_wake_test.c" "$H/harness.c"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
mkdir -p "$W/drivers/gpu/drm/xe"
cp "$X"/xe_pagefault.{c,h} "$X"/xe_pagefault_types.h "$X"/xe_device_types.h "$W/drivers/gpu/drm/xe/"
patch -s -p1 -d "$W" < "${PATCH:-$(ls "$HERE"/0001-*.patch)}"
for v in orig fixed; do
  if [ $v = orig ]; then from=$X; suite=pf_driver_as_is; else from=$W/drivers/gpu/drm/xe; suite=pf_with_fix; fi
  cp "$from"/xe_pagefault.{c,h} "$from"/xe_pagefault_types.h "$H/$v/"
  cp "$HERE/test/xe_stub.h" "$H/$v/stub/"
  for h in xe_bo xe_device xe_gt_printk xe_gt_types xe_gt_stats xe_log xe_migrate xe_pm xe_svm xe_trace_bo xe_vm; do
    echo '#include "stub/xe_stub.h"' > "$H/$v/$h.h"; done
  { echo "#define SUITE_NAME \"$suite\""; echo "#define VARIANT_PATH \"$v/xe_pagefault.c\""
    for f in xe_pagefault_init xe_pagefault_reset xe_pagefault_handler xe_pagefault_print_info xe_vm_find_vma_by_addr xe_svm_handle_pagefault; do echo "#define $f ${v}_$f"; done
    echo '#include "../harness.c"'; } > "$H/$v/$v.c"
done
cmp "$X/xe_pagefault.c" "$H/orig/xe_pagefault.c" && echo "driver file under test is byte for byte tree's own"
echo 'obj-y += orig/orig.o fixed/fixed.o' > "$H/Makefile"
G=$T/drivers/gpu/drm
grep -q xe_pf_harness "$G/Makefile" || echo 'obj-$(CONFIG_XE_PF_HARNESS) += xe_pf_harness/' >> "$G/Makefile"
grep -q XE_PF_HARNESS "$G/Kconfig" || sed -i '0,/^config DRM_GPUSVM$/s//config XE_PF_HARNESS\n\tbool "xe page fault queue on real workqueues"\n\tdepends on KUNIT=y \&\& DRM=y\n\tselect DRM_EXEC\n\nconfig DRM_GPUSVM/' "$G/Kconfig"
printf 'CONFIG_%s=y\n' KUNIT VIRTIO_UML UML_PCI_OVER_VIRTIO PCI DRM XE_PF_HARNESS SMP DEBUG_KERNEL PROVE_LOCKING DEBUG_ATOMIC_SLEEP HIGH_RES_TIMERS > "$O/.config"
make -s -C "$T" ARCH=um O="$O" olddefconfig 2>/dev/null
make -s -C "$T" ARCH=um O="$O" -j"$(nproc)" 2>&1 | grep -E 'error|Error' || true
run() { "$O/linux" mem=512M kunit_shutdown=halt "kunit.filter_glob=$1.*" con0=fd:0,fd:1 con=null </dev/null > "$O/$1.log" 2>&1 || true; }
run pf_driver_as_is & run pf_with_fix & wait
for s in pf_driver_as_is pf_with_fix; do
  grep -a -E 'Subtest|^ *(ok|not ok)|# (default|closed|unrel|mixed|storm)|WARNING: possible' "$O/$s.log" | grep -a -v 'marked slow\|EXPECTATION\|speed: slow'
done
