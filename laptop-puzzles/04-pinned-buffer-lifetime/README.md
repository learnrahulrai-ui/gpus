# P04 — pinned host buffer changes before an asynchronous copy completes

The host allocates 1,024 pinned floats and fills them with 1. The same CUDA stream receives:
1. a delay kernel;
2. an asynchronous host-to-device copy.

The CPU then changes all 1,024 source values to 9 before the stream completes.

## Tasks

1. Draw the stream queue in order. Put the CPU writes on a separate timeline.
2. Mark when the copy can begin. The delay kernel is earlier in the same stream.
3. Mark when the host changes the pinned buffer.
4. State the required host-buffer lifetime for an asynchronous transfer.
5. Compare the observed counts of 1 and 9.
6. Repeat with 1, 1,024 and 1,048,576 floats. Record the copy completion time and the observed counts.
7. Explain why a pageable-memory test is not an equivalent control for this pinned-memory test.

## Run

```sh
./laptop-puzzles/build/pinned_lifetime
```

The intended data set is 1,024 values of 1. A safe transfer must keep the source unchanged until the asynchronous copy completes. This source deliberately changes it early.

## Source

[pinned_lifetime.cu](pinned_lifetime.cu)
