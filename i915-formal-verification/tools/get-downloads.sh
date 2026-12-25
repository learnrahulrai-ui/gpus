#!/usr/bin/env bash
# Fetches everything big that was used for these finds, in exactly the same versions.
# It is not stored in this repository: it is public, it is many gigabytes, and GitHub refuses big files.
#
#   ./get-downloads.sh FOLDER PART...        parts: tla igc mesa kernel igt rattle mail all
#
#   tla     2 MB    TLC, runs all .tla models
#   igc     260 MB  five builds of Intel's compiler and its offline tool ocloc (packages, not installed)
#   mesa    930 MB  Mesa, newest commit used and release 26.3.3
#   kernel  2.2 GB  Intel's kernel tree, drm-xe-next at the commit all patches were checked against
#   igt     80 MB   Intel's kernel test suite
#   rattle  1 GB    Anthropic's language Rattle (its build needs much more)
#   mail    50 MB   months of the intel-xe mailing list which were searched
#
# Needs: curl, git, sha256sum. No root. Every compiler package is compared with its checksum.
set -euo pipefail
[ $# -ge 2 ] || { sed -n "2,15p" "$0" | sed 's/^# \{0,1\}//'; exit 1; }
D=$1; shift; mkdir -p "$D"; D=$(cd "$D" && pwd); BAD=0
get() { # sha256 folder name url...
  local sum=$1 dir=$D/$2 name=$3 u; shift 3; mkdir -p "$dir"
  ok() { [ -f "$dir/$name" ] && [ "$(sha256sum "$dir/$name" | cut -d' ' -f1)" = "$sum" ]; }
  if ok; then echo "have    $name"; return; fi
  for u in "$@"; do curl -fsSL --retry 2 -o "$dir/$name" "$u" 2>/dev/null && ok && { echo "fetched $name"; return; }; done
  echo "FAILED  $name (gone, or another content)"; rm -f "$dir/$name"; BAD=1
}
commit() { # folder url commit
  [ -d "$D/$1/.git" ] || git init -q "$D/$1"
  git -C "$D/$1" cat-file -e "$3^{commit}" 2>/dev/null || git -C "$D/$1" fetch -q --depth 1 "$2" "$3" || { echo "FAILED  $1"; BAD=1; return; }
  git -C "$D/$1" checkout -q "$3" && echo "ready   $1 at ${3:0:12}"
}
tla() { # this file is rebuilt from time to time under the same name, so its checksum is not fixed
  mkdir -p "$D/tla"; [ -s "$D/tla/tla2tools.jar" ] || curl -fsSL -o "$D/tla/tla2tools.jar" https://github.com/tlaplus/tlaplus/releases/download/v1.8.0/tla2tools.jar && echo "ready   tla2tools.jar" || { echo "FAILED  tla2tools.jar"; BAD=1; }
}
igc() {
  local A=https://archive.archlinux.org/packages/i L='https://launchpad.net/~kobuk-team/+archive/ubuntu/intel-graphics/+files' S=https://snapshot.debian.org/file U=https://launchpad.net/ubuntu/+archive/primary/+files P=http://archive.ubuntu.com/ubuntu/pool/universe/i
  # Arch: compiler 2.44.5 (LLVM 22)
  get 9be5b9813c8449c187fc68c20933bb79279ad24e0c87c60a3cdf4ed00543ddb0 igc/arch intel-graphics-compiler-2.44.5-1-x86_64.pkg.tar.zst "$A/intel-graphics-compiler/intel-graphics-compiler-1%3A2.44.5-1-x86_64.pkg.tar.zst"
  get 88ad029b598bffc48abdc75beb9ae17f9fe2745fbb19a4b4cc09fcd3ff7e8f23 igc/arch intel-compute-runtime-26.44.40734.8-1-x86_64.pkg.tar.zst "$A/intel-compute-runtime/intel-compute-runtime-26.44.40734.8-1-x86_64.pkg.tar.zst"
  # Ubuntu graphics archive (ppa:kobuk-team/intel-graphics): 2.43.10 (LLVM 22)
  get a0f23c50c171827db4e132b953cd489441ae45dff840aa770a67bd4b8ec186a3 igc/ppa libigc2_2.43.10-1~24.04_amd64.deb "$L/libigc2_2.43.10-1~24.04_amd64.deb"
  get 432cf6def63d67117b1225de8da728949a37a0cb78bc792044620608191ec32b igc/ppa libigdfcl2_2.43.10-1~24.04_amd64.deb "$L/libigdfcl2_2.43.10-1~24.04_amd64.deb"
  get 1563123bef4fca1fbe13f03352a36afd9fb2ad6a0031509c1ba6cac1f87af301 igc/ppa intel-ocloc_26.44.40734.11-1~24.04~ppa1_amd64.deb "$L/intel-ocloc_26.44.40734.11-1~24.04~ppa1_amd64.deb"
  # Debian: 2.40.14 (LLVM 16)
  get 5ccd335c0427ece223409aafa83e7fbf0980663015dd31cf0bbd4268bb7b4831 igc/debian libigc2_2.40.14-1_amd64.deb $S/1a6e0f8bef36f9b30ffc703f0bcd9a5213044538/libigc2_2.40.14-1_amd64.deb
  get c9e5330906410dec170ffc11427255af0fb66f7914eb8a2cb789496443b9a384 igc/debian libigdfcl2_2.40.14-1_amd64.deb $S/09f7866566b131d9a3ab2448a395cea495127796/libigdfcl2_2.40.14-1_amd64.deb
  get 6157b864ac4ffa9ab7c9e099bd41713e4a9f051ec007262c11f8f95e328535f4 igc/debian intel-ocloc_26.27.39122.14-1_amd64.deb $S/6f9175be1a4ca0daa44fec21dfc1fbb8cf9c95af/intel-ocloc_26.27.39122.14-1_amd64.deb
  # conda-forge: 2.43.11 (LLVM 16), used with Debian's ocloc
  get 654e18b695b339c7b60e8d4e0df2c732d867b14b2a98ea9d8d3da05e78c35c05 igc/conda intel-graphics-compiler-2.43.11-hd50e962_0.conda https://conda.anaconda.org/conda-forge/linux-64/intel-graphics-compiler-2.43.11-hd50e962_0.conda
  # Ubuntu 24.04, normal archive: 1.0.15468 (LLVM 14)
  get 5727c98f48b4516233c99fc0df209a4ed06ef636028df75299c626e9f95c31bb igc/ubuntu2404 libigc1_1.0.15468.25-2ubuntu0.1_amd64.deb $P/intel-graphics-compiler/libigc1_1.0.15468.25-2ubuntu0.1_amd64.deb $U/libigc1_1.0.15468.25-2ubuntu0.1_amd64.deb
  get 1b17e07265186cf72246ac36b2c645de19931c5234d8d5144eb3098588893730 igc/ubuntu2404 libigdfcl1_1.0.15468.25-2ubuntu0.1_amd64.deb $P/intel-graphics-compiler/libigdfcl1_1.0.15468.25-2ubuntu0.1_amd64.deb $U/libigdfcl1_1.0.15468.25-2ubuntu0.1_amd64.deb
  get 003aab994a91f190e5e895130889fbda7ecb817a9be280e6832beeb6a04c3bd1 igc/ubuntu2404 intel-ocloc_23.43.27642.40-1ubuntu3_amd64.deb $P/intel-compute-runtime/intel-ocloc_23.43.27642.40-1ubuntu3_amd64.deb $U/intel-ocloc_23.43.27642.40-1ubuntu3_amd64.deb
  echo "Unpack a .deb without installing it: dpkg-deb -x FILE FOLDER"
}
mesa() { commit mesa-main https://gitlab.freedesktop.org/mesa/mesa.git f725b21c8d5c0e3498ff119969902a69f859c844; commit mesa-26.3.3 https://gitlab.freedesktop.org/mesa/mesa.git fdf425f62482414d8de33b623f2519819b5cb6a0; }
kernel() { commit linux-drm-xe-next https://gitlab.freedesktop.org/drm/xe/kernel.git 98209c0af1b6728dbf0f9092b0c970016ad9faaf; }
igt() { commit igt-gpu-tools https://gitlab.freedesktop.org/drm/igt-gpu-tools.git 366c264e125cf0798547ef4a4cbb58b915f25313; }
rattle() { commit rattle https://github.com/anthropics/rattle.git 3237c1496bb7566637d2bacf51c67d8c984d4e56; }
mail() { mkdir -p "$D/mail"; for m in 2026-February 2026-March 2026-June 2026-September 2026-December; do [ -s "$D/mail/$m.txt.gz" ] || curl -fsSL -o "$D/mail/$m.txt.gz" "https://lists.freedesktop.org/archives/intel-xe/$m.txt.gz" && echo "ready   intel-xe $m" || { echo "FAILED  $m"; BAD=1; }; done; }
for p in "$@"; do case $p in tla|igc|mesa|kernel|igt|rattle|mail) $p;; all) tla; igc; mesa; kernel; igt; rattle; mail;; *) echo "unknown part: $p"; exit 1;; esac; done
[ $BAD = 0 ] && echo "All parts complete: $D" || { echo "Some files are missing, see FAILED above."; exit 1; }
