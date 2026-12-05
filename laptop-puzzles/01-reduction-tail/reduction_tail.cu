#include <cuda_runtime.h>

#include <cstdio>
#include <vector>

__global__ void reduce_bad(const int* input, int* output)
{
    extern __shared__ int partial[];
    const unsigned int tid = threadIdx.x;

    partial[tid] = input[tid];
    __syncthreads();

    for (unsigned int stride = blockDim.x / 2; stride > 0; stride >>= 1) {
        if (tid < stride) {
            partial[tid] += partial[tid + stride];
        }
        __syncthreads();
    }

    if (tid == 0) {
        output[0] = partial[0];
    }
}

int main()
{
    constexpr unsigned int count = 96;
    std::vector<int> host_input(count);
    for (unsigned int i = 0; i < count; ++i) {
        host_input[i] = static_cast<int>(i + 1);
    }

    int* device_input = nullptr;
    int* device_output = nullptr;
    if (cudaMalloc(reinterpret_cast<void**>(&device_input),
                   count * sizeof(int)) != cudaSuccess) {
        return 1;
    }
    if (cudaMalloc(reinterpret_cast<void**>(&device_output),
                   sizeof(int)) != cudaSuccess) {
        cudaFree(device_input);
        return 1;
    }

    cudaError_t error = cudaMemcpy(device_input, host_input.data(),
                                   count * sizeof(int),
                                   cudaMemcpyHostToDevice);
    if (error == cudaSuccess) {
        reduce_bad<<<1, count, count * sizeof(int)>>>(device_input,
                                                      device_output);
        error = cudaGetLastError();
    }
    if (error == cudaSuccess) {
        error = cudaDeviceSynchronize();
    }

    int actual = 0;
    if (error == cudaSuccess) {
        error = cudaMemcpy(&actual, device_output, sizeof(int),
                           cudaMemcpyDeviceToHost);
    }

    const int expected = static_cast<int>(count * (count + 1) / 2);
    if (error == cudaSuccess) {
        std::printf("count=%u expected=%d actual=%d\n",
                    count, expected, actual);
    } else {
        std::printf("CUDA error: %s\n", cudaGetErrorString(error));
    }

    cudaFree(device_output);
    cudaFree(device_input);
    return error == cudaSuccess && actual == expected ? 0 : 2;
}
