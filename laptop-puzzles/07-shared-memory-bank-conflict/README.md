# P07 — transpose with a 32 × 32 shared-memory tile

This is a performance puzzle, not a wrong-result puzzle.

The kernel transposes a 1,024 × 1,024 float matrix. Each block has 32 × 32 threads and a 32 × 32 shared-memory tile.

The input and output values are checked. The program also measures repeated kernel launches with CUDA events.

## Tasks

1. Draw one warp: lanes 0 through 31. In this block layout, `threadIdx.x` changes across the warp while `threadIdx.y` stays fixed.
2. Draw the shared tile as 32 rows × 32 columns.
3. For the load and store phases, write the shared-memory word index used by lane 0 through lane 31.
4. Use the bank mapping `bank = word_index mod 32` for 32-bit words. Count the number of distinct banks used by the warp in each phase.
5. Verify that the transposed output is correct before discussing timing.
6. Run at least 10 times. Record median time, not only the fastest time.
7. Use `ncu --set full` if Nsight Compute is installed. Record the exact profiler version and the shared-memory bank-conflict metrics it reports.
8. Create a separate variant and test a changed shared tile layout. Do not overwrite the original.

## Run

```sh
./laptop-puzzles/build/transpose_bank_conflict
```

Optional profiler:

```sh
ncu --set full ./laptop-puzzles/build/transpose_bank_conflict
```

Timing is not a fixed expected number. Clock state, driver, temperature and profiler overhead change it. The correctness comparison is deterministic.

## Source

[transpose_bank_conflict.cu](transpose_bank_conflict.cu)
