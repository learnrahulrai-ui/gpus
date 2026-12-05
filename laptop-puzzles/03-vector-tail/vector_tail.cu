#include <cuda_runtime.h>

#include <cstdio>
#include <vector>

__global__ void sum_four_bad(const float* input, float* output, int count)
{
    const int vector_index =
        static_cast<int>(blockIdx.x * blockDim.x + threadIdx.x);
    const int base = vector_index * 4;

    if (base < count) {
        const float4 values =
            reinterpret_cast<const float4*>(input)[vector_index];
        output[vector_index] =
            values.x + values.y + values.z + values.w;
    }
}

int main()
{
    constexpr int count = 67;
    constexpr int groups = (count + 3) / 4;
    std::vector<float> host_input(count);
    std::vector<float> host_output(groups, 0.0F);

    for (int i = 0; i < count; ++i) {
        host_input[static_cast<size_t>(i)] = static_cast<float>(i + 1);
    }

    float* device_input = nullptr;
    float* device_output = nullptr;
    cudaError_t error = cudaMalloc(reinterpret_cast<void**>(&device_input),
                                   count * sizeof(float));
    if (error == cudaSuccess) {
        error = cudaMalloc(reinterpret_cast<void**>(&device_output),
                           groups * sizeof(float));
    }
    if (error == cudaSuccess) {
        error = cudaMemcpy(device_input, host_input.data(),
                           count * sizeof(float), cudaMemcpyHostToDevice);
    }
    if (error == cudaSuccess) {
        constexpr int threads = 128;
        const int blocks = (groups + threads - 1) / threads;
        sum_four_bad<<<blocks, threads>>>(device_input, device_output, count);
        error = cudaGetLastError();
    }
    if (error == cudaSuccess) {
        error = cudaDeviceSynchronize();
    }
    if (error == cudaSuccess) {
        error = cudaMemcpy(host_output.data(), device_output,
                           groups * sizeof(float), cudaMemcpyDeviceToHost);
    }

    if (error == cudaSuccess) {
        int mismatches = 0;
        for (int group = 0; group < groups; ++group) {
            const int base = group * 4;
            const int valid = (count - base < 4) ? count - base : 4;
            float expected = 0.0F;
            for (int j = 0; j < valid; ++j) {
                expected += host_input[static_cast<size_t>(base + j)];
            }
            if (host_output[static_cast<size_t>(group)] != expected) {
                ++mismatches;
            }
            if (group == groups - 1) {
                std::printf("last_group=%d valid_values=%d expected=%.1f actual=%.1f\n",
                            group, valid, expected,
                            host_output[static_cast<size_t>(group)]);
            }
        }
        std::printf("groups=%d mismatches=%d\n", groups, mismatches);
    } else {
        std::printf("CUDA error: %s\n", cudaGetErrorString(error));
    }

    if (device_output != nullptr) cudaFree(device_output);
    if (device_input != nullptr) cudaFree(device_input);
    return error == cudaSuccess ? 0 : 2;
}
