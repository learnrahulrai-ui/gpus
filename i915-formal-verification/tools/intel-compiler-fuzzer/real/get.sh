#!/bin/bash
# get.sh PACKAGE: fetch source of a package, keep only its OpenCL files
O="-o Dir::Etc::sourcelist=$R/apt/src.list -o Dir::Etc::sourceparts=/dev/null -o Dir::State::lists=$R/apt/lists"
p=$1; mkdir -p $R/dl/$p $R/cl/$p; cd $R/dl/$p
apt-get $O source --download-only $p > get.log 2>&1; t=$(ls *.orig.tar.* 2>/dev/null | grep -v asc | head -1); [ -z "$t" ] && t=$(ls *.tar.* | head -1)
tar -tf $t 2>/dev/null | grep -E '\.(cl|clh|cl\.h|ocl|clinc|opencl)$|/opencl/.*\.h$|/kernels/.*\.h$|\.hlsl$|\.comp$' > list.txt; tar -xf $t -C $R/cl/$p -T list.txt 2>/dev/null; echo "$p: $(grep -c '\.cl$' list.txt) kernel files, $(du -sh . | cut -f1) archive"; rm -f *.tar.* 
