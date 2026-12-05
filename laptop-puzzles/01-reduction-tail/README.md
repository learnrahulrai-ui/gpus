# P01 — reduction with 96 inputs

The program loads the integers 1 through 96 into one block. It starts with 96 threads and uses these reduction strides:

```text
96 threads
48 → 24 → 12 → 6 → 3 → 1
```

Expected arithmetic result:

```text
1 + 2 + ... + 96 = 96 × 97 / 2 = 4656
```

The deliberately faulty kernel prints 3072 on the recorded algorithm. Do not change the kernel before you complete the worksheet.

## Tasks

1. Draw the 96 shared-memory entries vertically. Put the initial values 1–96 in them.
2. For each stride 48, 24, 12, 6, 3 and 1, mark every read pair and every written entry.
3. Record which original input indices contribute to entry 0 after each pass.
4. Calculate the missing contribution from the original values. Check that 3072 plus that contribution equals 4656.
5. Change only the input count and launch size in a separate copy. Test 32, 64, 96 and 128. Record which sizes pass.
6. Explain why a power-of-two-only test set does not expose the same failure.

## Run

```sh
./laptop-puzzles/build/reduction_tail
```

Expected: 4656. Faulty result for N=96: 3072. Exit status 2 means the comparison found the mismatch.

## Source

[reduction_tail.cu](reduction_tail.cu)
