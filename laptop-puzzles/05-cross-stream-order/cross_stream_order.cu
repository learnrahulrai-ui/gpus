#include <cuda_runtime.h>

#include <cstdio>

__global__ void delayed_fill(int* data, int count,
                             unsigned long long delay_cycles)
{
    if (threadIdx.x == 0) {
        const unsigned long long start = clock64();
        while (clock64() - start < delay_cycles) {
        }
    }
    __syncthreads();

    for (int i = static_cast<int>(threadIdx.x); i < count;
         i += static_cast<int>(blockDim.x)) {
        data[i] = 7;
    }
}

__global__ void read_first(const int* data, int* result)
{
    if (blockIdx.x == 0 && threadIdx.x == 0) {
        result[0] = data[0];
    }
}

int main()
{
    constexpr int count = 1 << 20;
    constexpr int trials = 10;
    const size_t bytes = static_cast<size_t>(count) * sizeof(int);

    int* device_data = nullptr;
    int* device_result = nullptr;
    cudaStream_t producer_stream{};
    cudaStream_t consumer_stream{};

    cudaError_t error = cudaMalloc(reinterpret_cast<void**>(&device_data),
                                   bytes);
    if (error == cudaSuccess) {
        error = cudaMalloc(reinterpret_cast<void**>(&device_result),
                           sizeof(int));
    }
    if (error == cudaSuccess) {
        error = cudaStreamCreateWithFlags(&producer_stream,
                                          cudaStreamNonBlocking);
    }
    if (error == cudaSuccess) {
        error = cudaStreamCreateWithFlags(&consumer_stream,
                                          cudaStreamNonBlocking);
    }

    int stale = 0;
    int fresh = 0;
    int other = 0;

    for (int trial = 0; error == cudaSuccess && trial < trials; ++trial) {
        error = cudaMemset(device_data, 0, bytes);
        if (error == cudaSuccess) {
            error = cudaDeviceSynchronize();
        }
        if (error == cudaSuccess) {
            delayed_fill<<<1, 256, 0, producer_stream>>>(
                device_data, count, 50000000ULL);
            error = cudaGetLastError();
        }
        if (error == cudaSuccess) {
            read_first<<<1, 1, 0, consumer_stream>>>(device_data,
                                                     device_result);
            error = cudaGetLastError();
        }
        if (error == cudaSuccess) {
            error = cudaDeviceSynchronize();
        }

        int value = -1;
        if (error == cudaSuccess) {
            error = cudaMemcpy(&value, device_result, sizeof(int),
                               cudaMemcpyDeviceToHost);
        }
        if (error == cudaSuccess) {
            if (value == 0) ++stale;
            else if (value == 7) ++fresh;
            else ++other;
            std::printf("trial=%d observed=%d\n", trial, value);
        }
    }

    std::printf("trials=%d stale=%d fresh=%d other=%d\n",
                trials, stale, fresh, other);

    if (consumer_stream != nullptr) cudaStreamDestroy(consumer_stream);
    if (producer_stream != nullptr) cudaStreamDestroy(producer_stream);
    if (device_result != nullptr) cudaFree(device_result);
    if (device_data != nullptr) cudaFree(device_data);

    if (error != cudaSuccess) {
        std::printf("CUDA error: %s\n", cudaGetErrorString(error));
        return 2;
    }
    return 0;
}
