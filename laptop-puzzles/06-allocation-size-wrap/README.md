# P06 — allocation size wraps before cudaMalloc

This is a CPU-only arithmetic exercise. It does not allocate 4 GiB of GPU memory.

Input:
- width = 65,536 elements
- height = 16,384 rows
- element size = 4 bytes

## Tasks

1. Calculate 65,536 × 16,384 = 1,073,741,824 elements.
2. Multiply by 4 using 32-bit unsigned arithmetic.
3. Calculate the same byte count using 64-bit arithmetic.
4. Compare the two values.
5. Repeat with width 65,535 and height 16,384.
6. State which expression must be evaluated in a type wide enough to hold the final byte count before the multiplication occurs.

## Run

```sh
./laptop-puzzles/build/allocation_size
```

Expected:
- 32-bit byte count: 0 after modulo-2^32 wrap
- 64-bit byte count: 4,294,967,296 bytes (4 GiB)

No GPU allocation is attempted.

## Source

[allocation_size.cpp](allocation_size.cpp)
