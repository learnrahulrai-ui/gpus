#include <cuda_runtime.h>
#include <cstdio>
#include <vector>

__global__ void opencv_style_warp_reduce(const int *input, int *output)
{
    __shared__ volatile int shared_values[128];

    const unsigned int tid = threadIdx.x;
    const unsigned int lane = tid & 31U;
    volatile int *warp_values = shared_values + (tid - lane);

    warp_values[lane] = input[blockIdx.x * blockDim.x + tid];

    // Make the initial 32 lane values visible before the reduction starts.
    // This does not order the five read/modify/write stages below.
    __syncthreads();

    if (lane < 16U) {
        int partial = warp_values[lane];

        warp_values[lane] = partial = partial + warp_values[lane + 16U];
        warp_values[lane] = partial = partial + warp_values[lane + 8U];
        warp_values[lane] = partial = partial + warp_values[lane + 4U];
        warp_values[lane] = partial = partial + warp_values[lane + 2U];
        warp_values[lane] = partial = partial + warp_values[lane + 1U];
    }

    output[blockIdx.x * blockDim.x + tid] = *warp_values;
}

int main()
{
    constexpr int threads = 128;
    std::vector<int> host_input(threads);
    std::vector<int> host_output(threads, -1);

    for (int i = 0; i < threads; ++i) host_input[i] = i + 1;

    int *device_input = nullptr;
    int *device_output = nullptr;

    if (cudaMalloc(&device_input, threads * sizeof(int)) != cudaSuccess) return 1;
    if (cudaMalloc(&device_output, threads * sizeof(int)) != cudaSuccess) {
        cudaFree(device_input);
        return 2;
    }

    cudaError_t error = cudaMemcpy(device_input, host_input.data(),
                                   threads * sizeof(int), cudaMemcpyHostToDevice);
    if (error == cudaSuccess) {
        opencv_style_warp_reduce<<<1, threads>>>(device_input, device_output);
        error = cudaGetLastError();
    }
    if (error == cudaSuccess) error = cudaDeviceSynchronize();
    if (error == cudaSuccess) {
        error = cudaMemcpy(host_output.data(), device_output,
                           threads * sizeof(int), cudaMemcpyDeviceToHost);
    }

    int mismatches = 0;
    if (error == cudaSuccess) {
        for (int tid = 0; tid < threads; ++tid) {
            const int warp_base = (tid / 32) * 32;
            const int expected = (warp_base + 1 + warp_base + 32) * 32 / 2;
            if (host_output[tid] != expected) ++mismatches;
        }
        std::printf("mismatches=%d of %d threads\n", mismatches, threads);
    } else {
        std::printf("CUDA error: %s\n", cudaGetErrorString(error));
    }

    cudaFree(device_output);
    cudaFree(device_input);
    return error == cudaSuccess ? 0 : 3;
}
