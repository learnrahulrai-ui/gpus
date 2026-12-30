How to post: https://github.com/intel/intel-graphics-compiler/issues/new . Title field: the line after TITLE. Text field: everything below the line of dashes.

TITLE: sub_group_clustered_reduce_* inside an if overwrites the values of lanes which did not enter it

-----------------------------------------------------------------------------

Found and written with the help of an AI coding assistant. We have not run this on Intel hardware. The evidence is the generated code shown below, and a software model of the EU that executes it.

## Problem

```c
uint x = a[i];
if (c[i] & 1)
   x = sub_group_clustered_reduce_xor(x, 2u);
r[i] = x;
```

Lane 0 has x = 5 and enters the `if`. Lane 1 has x = 9 and does not. Lane 1 must keep **9**. IGC 2.44.5 gives it **5**.

Battlemage, 16 lanes:

```
(f0.0) goto (16|M0)  ...
(W)    mov (16|M0)   r19.0<1>:ud  0x0:uw                                <- identity for inactive lanes, right
       mov (16|M0)   r19.0<1>:f   r15.0<1;1,0>:f
(W)    xor (16|M0)   r15.0<1>:d   r19.0<2;2,0>:ud  r19.1<2;2,0>:ud      <- (W): also writes the lanes which skipped the block
```

r15 is x. OpenCL allows this use: these functions "need not be encountered by all work items in a sub-group executing the kernel".

## Versions

Wrong with 2.40.14, 2.43.10, 2.43.11, 2.44.5 and a build of master f690610, on Battlemage, Panther Lake and Arc A-series, with 16 and 32 lanes. Also with 1.0.15468. With 2.44.5, inside an `if`, cluster sizes 2 to 16:

| type | wrong operations |
|---|---|
| short | all seven: add, mul, min, max, and, or, xor |
| int | all except mul |
| long, ulong | Arc A-series: all. Battlemage: all except add. These are also wrong in an if/else |

The other sub-group functions we tried inside an `if` or a loop are right: non-uniform reductions, scans, shuffles.

## Cause

`ReductionClusteredExpandHelper()` in `EmitVISAPass.cpp`: the helper steps need NoMask, and the last instruction, which writes the result, has it as well. The result may share its register with a value that the inactive lanes still need. `emitReductionClusteredInPlace()` (Xe3P) does the same in its last step. The change of 29 December in `ReductionClusteredExpandHelper()` (70989973, 64-bit types) does not touch this.

## Possible fix

Emit only the last step with the execution mask. Draft: https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/draft-fix/DRAFT-clustered-reduction.patch . Built with master f690610 and LLVM 17 together with our other drafts; with it our tests give the right values in the software model for Battlemage, Panther Lake and Arc A-series. The draft does not cover 64-bit types, which take another path and are wrong in the same way. It still applies to 17a09073.

Kernel: https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/check/clustered.cl . Tests C1 in https://github.com/learnrahulrai-ui/gpus/blob/claude/awesome-hawking-mf13cx/i915-formal-verification/intel-official-compiler/check/igc-check.c compare the chip with the CPU.
