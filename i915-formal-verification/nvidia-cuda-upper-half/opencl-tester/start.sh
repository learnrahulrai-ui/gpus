#!/bin/bash
# Looks for wrong results of NVIDIA's compiler, 10 minutes:   bash start.sh
# Longer, 60 minutes:                                         bash start.sh -m 60
# It installs 2 Python packages only inside this folder (.v). Remove the folder and everything is gone. No sudo.
cd "$(dirname "$0")" || exit 2; die() { echo "STOP: $*"; exit 2; }
command -v python3 > /dev/null || die "python3 is missing"
[ -x .v/bin/pip ] || python3 -m venv .v > /dev/null 2>&1 || die "run: sudo apt install python3-venv     and then again: bash start.sh"
.v/bin/python -c 'import pyopencl, numpy' 2> /dev/null || .v/bin/pip install -q pyopencl numpy || die "could not get pyopencl and numpy"
case "$*" in *-p*) ;; *) ls /etc/OpenCL/vendors/*nvidia* > /dev/null 2>&1 || die "NVIDIA's OpenCL part is missing. Find its name: apt search libnvidia-compute     and install the one with your driver's number";; esac
.v/bin/python hunt.py "$@" 2>&1 | tee hunt.txt
