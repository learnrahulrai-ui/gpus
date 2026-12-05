import torch
import torch.nn.functional as F

NUMEL = 7_872_000 * 16
WARMUP = 5
ITERATIONS = 50

def benchmark(function):
    for _ in range(WARMUP):
        function()

    start = torch.cuda.Event(enable_timing=True)
    end = torch.cuda.Event(enable_timing=True)
    torch.cuda.synchronize()

    start.record()
    for _ in range(ITERATIONS):
        function()
    end.record()
    torch.cuda.synchronize()

    return start.elapsed_time(end) / ITERATIONS


def main():
    if not torch.cuda.is_available():
        raise RuntimeError("CUDA-enabled PyTorch is required")
    if not hasattr(F, "rms_norm"):
        raise RuntimeError("This PyTorch build does not expose torch.nn.functional.rms_norm")

    print("torch:", torch.__version__)
    print("GPU:", torch.cuda.get_device_name(0))
    print("fixed elements:", NUMEL)

    for width in (16, 32, 64, 128, 1024):
        if NUMEL % width:
            raise ValueError(f"NUMEL must be divisible by width {width}")

        x = torch.randn(
            NUMEL // width, width, device="cuda", dtype=torch.float16
        )
        weight = torch.ones(width, device="cuda", dtype=torch.float16)

        milliseconds = benchmark(
            lambda: F.rms_norm(x, (width,), weight)
        )

        # One input read plus one output write.
        bytes_moved = 2 * x.numel() * x.element_size()
        gigabytes_per_second = bytes_moved / milliseconds / 1e6

        print(
            f"width={width:4d} rows={x.shape[0]:9d} "
            f"time={milliseconds:8.3f} ms "
            f"estimated_bandwidth={gigabytes_per_second:8.1f} GB/s"
        )

        del x, weight


if __name__ == "__main__":
    main()
