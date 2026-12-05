# P03 — four-float load at a non-multiple tail

Input count: 67 floats. The kernel assigns four floats to each output.

```text
67 / 4 = 16 remainder 3
ceil(67 / 4) = 17 output groups
group 0 ... 15: 4 valid floats each
group 16: 3 valid floats
```

The last valid group contains 65, 66 and 67. Its expected sum is 198. The kernel performs a 16-byte `float4` load for every group whose first element is in range.

## Tasks

1. Draw the input as a vertical array with indices 0 through 66.
2. Mark the 17 group bases: 0, 4, 8, ..., 64.
3. For group 16, write the four addresses read by the `float4` instruction.
4. Count valid addresses and invalid addresses.
5. Run Compute Sanitizer. Record the exact invalid read address, access size and source line.
6. Change the input count to 64, 65, 66, 67 and 68 in separate runs. Record which sizes trigger the final partial group.
7. Do not use the numerical output alone as proof; the out-of-bounds read can return arbitrary data.

## Run

```sh
./laptop-puzzles/build/vector_tail
compute-sanitizer --tool memcheck ./laptop-puzzles/build/vector_tail
```

Expected final group sum: 198. The actual final group result is undefined until the invalid read is removed. The process may print a mismatch or report a CUDA memory error.

## Source

[vector_tail.cu](vector_tail.cu)
