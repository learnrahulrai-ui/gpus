# Real OpenCL programs through Intel's compiler

These scripts feed real, unchanged OpenCL kernels from public programs (hashcat, darktable, GEGL, OpenCV, ArrayFire, x264, XMRig, ...) through Intel's
compiler, then look for the faults in `../../../intel-official-compiler/` in the machine code, or run the program in the GPU core model.

Paths are left as shell variables so you set them once:
- `$R`    this folder's working area (word lists, downloads, scratch).
- `$I`    the `igcx` harness (ocloc of several IGC versions; see `../ocl.sh`).
- `$INTEL` where a self-built IGC lives, as `$INTEL/lib-untouched` and `$INTEL/lib-repaired`.

Scripts:
- `get.sh PACKAGE`   fetch a Debian/Ubuntu source package, keep only its `.cl` files.
- `run.py DEV PART OF [FILTER]`   every kernel of a program through `mine.sh`, count faults ("HIT ..." lines a self-built IGC prints with `IGC_HIT=1`).
- `mine.sh DEV FILE OUT`   ocloc of a stock package with a self-built `libigc` (`MINE=untouched|repaired`).
- `hc.sh VER DEV FILE`   machine code of every kernel of a hashcat file, with hashcat's own compile defines (`opt.py` builds them).
- `inpl.py FILE.asm`   byte moves inside one register where a byte is read after an earlier move of the same group overwrote it.
- `rule.py VER DEV RULES`   hashcat's rule engine alone, words in and out, in the GPU core model.
- `hcrun.py VER DEV RULES`   hashcat's whole unchanged MD5 kernel in the model: does it find a password whose hash it was given? (see `../../../intel-official-compiler/4-HASHCAT.md`.)

The GPU core model, and `ocl.sh`, live one folder up and in `../../gpu-core-model/`.
