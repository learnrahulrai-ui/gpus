#include <cuda_runtime.h>

#include <cstdio>
#include <vector>

__global__ void delay_before_copy(unsigned long long cycles)
{
    if (blockIdx.x == 0 && threadIdx.x == 0) {
        const unsigned long long start = clock64();
        while (clock64() - start < cycles) {
        }
    }
}

int main()
{
    constexpr int count = 1024;
    constexpr size_t bytes = count * sizeof(float);

    float* host_source = nullptr;
    float* device_data = nullptr;
    cudaStream_t stream{};

    cudaError_t error = cudaHostAlloc(reinterpret_cast<void**>(&host_source),
                                      bytes, cudaHostAllocDefault);
    if (error != cudaSuccess) {
        std::printf("cudaHostAlloc: %s\n", cudaGetErrorString(error));
        return 1;
    }

    for (int i = 0; i < count; ++i) {
        host_source[i] = 1.0F;
    }

    error = cudaMalloc(reinterpret_cast<void**>(&device_data), bytes);
    if (error == cudaSuccess) {
        error = cudaStreamCreateWithFlags(&stream, cudaStreamNonBlocking);
    }
    if (error == cudaSuccess) {
        delay_before_copy<<<1, 1, 0, stream>>>(100000000ULL);
        error = cudaGetLastError();
    }
    if (error == cudaSuccess) {
        error = cudaMemcpyAsync(device_data, host_source, bytes,
                                cudaMemcpyHostToDevice, stream);
    }

    for (int i = 0; i < count; ++i) {
        host_source[i] = 9.0F;
    }

    if (error == cudaSuccess) {
        error = cudaStreamSynchronize(stream);
    }

    std::vector<float> observed(count, 0.0F);
    if (error == cudaSuccess) {
        error = cudaMemcpy(observed.data(), device_data, bytes,
                           cudaMemcpyDeviceToHost);
    }

    if (error == cudaSuccess) {
        int ones = 0;
        int nines = 0;
        int other = 0;
        for (float value : observed) {
            if (value == 1.0F) ++ones;
            else if (value == 9.0F) ++nines;
            else ++other;
        }
        std::printf("count=%d ones=%d nines=%d other=%d\n",
                    count, ones, nines, other);
    } else {
        std::printf("CUDA error: %s\n", cudaGetErrorString(error));
    }

    if (stream != nullptr) cudaStreamDestroy(stream);
    if (device_data != nullptr) cudaFree(device_data);
    if (host_source != nullptr) cudaFreeHost(host_source);
    return error == cudaSuccess ? 0 : 2;
}
