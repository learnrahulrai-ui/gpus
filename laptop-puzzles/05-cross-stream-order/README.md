# P05 — producer and consumer in different streams

The device buffer contains 1,048,576 integers. Before each trial, every element is set to 0.

- Producer stream: wait for 50,000,000 GPU clock cycles, then write 7 to every element.
- Consumer stream: read element 0 into a result buffer.
- The two streams are created with `cudaStreamNonBlocking`.
- No event or other dependency connects the streams.

## Tasks

1. Draw two separate stream queues. Do not draw an arrow between them unless the code creates one.
2. List the legal observations for the consumer: 0 or 7.
3. Run 10 trials and count stale (0), fresh (7) and other values.
4. Repeat the executable 10 times. Record every run.
5. If all results are 7, state whether that proves a producer-before-consumer guarantee. Support the answer from the stream contract, not from the observed timing.
6. Draw the additional dependency that the program needs. Implement it only in a separate copy after the original evidence is recorded.

## Run

```sh
./laptop-puzzles/build/cross_stream_order
```

This is a missing-ordering puzzle. The exact output depends on scheduling. A clean run is not proof of correctness.

## Source

[cross_stream_order.cu](cross_stream_order.cu)
