# Trial repairs for Jay, Mesa's new Intel shader compiler

**For study only. Do not submit these to Mesa.** An AI assistant wrote them to find the cause of each
bug: change one place, run the failing programs again, see if they pass.

What Mesa says:

- [`AGENTS.md`](https://gitlab.freedesktop.org/mesa/mesa/-/blob/main/AGENTS.md) asks AI agents not to
  change `src/intel/compiler/jay`, and points to the policy of that folder.
- [That policy](https://gitlab.freedesktop.org/mesa/mesa/-/blob/main/src/intel/compiler/jay/README.md): "You may use
  LLMs to improve quality (patch review & static analysis)." And: "Please do not use LLMs to try to
  improve velocity at the expense of quality (no vibecoding)."

So: report a bug in your own words, say that AI helped to find it, and do not attach these files.

## What they do

Base: Mesa commit `f725b21c8d5c` (23 December 2026). All 16 apply in order:
`for p in *.patch; do patch -p1 < $p; done`

Same 3000 random programs for Battlemage, final machine code executed by the model in
`tools/gpu-core-model/`:

| compiler | right | wrong result | compiler crashed | machine code which the model refuses | not comparable |
|---|---|---|---|---|---|
| untouched | 2843 | 25 | 16 | 39 | 77 |
| with trial repairs (0001 to 0014, and 0016) | 2922 | 0 | 0 | 0 | 78 |

Not run on a real GPU. A wrong result on this model is not yet a wrong picture on a screen.

| patch | entry in `tools/shader-compiler-fuzzer/BUGS.md` |
|---|---|
| 0001 | 1 |
| 0002 | 2 |
| 0003 | 3 |
| 0004 | 4 |
| 0005, 0007, 0016 | 5 (0007 also 8) |
| 0006 | 6 and 7 |
| 0008 | 9 |
| 0009 | 10 (race) |
| 0010 | 11 (race) |
| 0011 | 12 |
| 0012 | 13 |
| 0013 | 14 |
| 0014 | 15 (only read in the code) |
| 0015 | 16 (only read in the code) |
