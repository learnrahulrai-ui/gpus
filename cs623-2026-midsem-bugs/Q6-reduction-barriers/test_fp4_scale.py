import torch
import tensorrt_llm  # Registers torch.ops.trtllm.

def main():
    m = 512
    torch.manual_seed(0)
    rows = torch.arange(m)
    amplitude = (
        2.0 ** ((rows * 5) % 11 - 3)
        * (1 + (rows * 3 % 8) / 8)
    )

    for n in (12288, 8192):
        x = (torch.rand(m, n) - 0.5) * amplitude[:, None]
        x[rows, torch.randint(n, (m,))] = amplitude
        x = x.bfloat16().cuda()

        reference = 2688.0 / x.double().abs().amax(1, keepdim=True)
        actual = torch.ops.trtllm.calculate_nvfp4_global_scale(x, None)

        bad = (
            (actual.double() - reference).abs()
            > 1e-4 + 2e-6 * reference.abs()
        ).sum().item()

        print(f"n={n}: {bad} of {m} tokens differ from the float64 reference")


if __name__ == "__main__":
    main()
