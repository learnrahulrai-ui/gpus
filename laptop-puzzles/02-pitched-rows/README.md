# P02 — 2D allocation with a physical row pitch

The host matrix has 5 rows and 33 columns. Its values are:

```text
input[row][column] = row × 100 + column
row 0: 0 ... 32
row 1: 100 ... 132
row 2: 200 ... 232
row 3: 300 ... 332
row 4: 400 ... 432
```

The device allocation uses `cudaMallocPitch`. The returned pitch is printed in bytes. The kernel receives that pitch but uses a different row step when it reads the source.

## Tasks

1. Record `pitch_bytes` from the run.
2. Calculate `pitch_bytes / 4`; this is the physical row step in 32-bit floats.
3. Compare that value with 33, the logical column count.
4. Draw the first two physical rows. Mark the 33 data floats and the padding bytes.
5. Explain the observed value at output[1][0]. Do not assume the pitch is 512 bytes; use the value printed by your GPU.
6. Make a separate test with widths 32, 33 and 65. Record which width hides the defect and which exposes it.

## Run

```sh
./laptop-puzzles/build/pitched_rows
```

Expected output[1][0] is 100. The program prints the actual value, the pitch and the total mismatch count.

## Source

[pitched_rows.cu](pitched_rows.cu)
