#include <cuda_runtime.h>

#include <cstdio>
#include <vector>

__global__ void copy_rows_bad(const float* source, float* destination,
                              size_t pitch_bytes, int width, int height)
{
    const int column = static_cast<int>(blockIdx.x * blockDim.x + threadIdx.x);
    const int row = static_cast<int>(blockIdx.y * blockDim.y + threadIdx.y);

    if (row < height && column < width) {
        (void)pitch_bytes;
        const size_t source_index =
            static_cast<size_t>(row) * static_cast<size_t>(width) +
            static_cast<size_t>(column);
        const size_t destination_index =
            static_cast<size_t>(row) * static_cast<size_t>(width) +
            static_cast<size_t>(column);
        destination[destination_index] = source[source_index];
    }
}

int main()
{
    constexpr int width = 33;
    constexpr int height = 5;
    const size_t row_bytes = static_cast<size_t>(width) * sizeof(float);
    const size_t total_bytes = row_bytes * static_cast<size_t>(height);

    std::vector<float> host_input(static_cast<size_t>(width * height));
    std::vector<float> host_output(static_cast<size_t>(width * height), -1.0F);

    for (int row = 0; row < height; ++row) {
        for (int column = 0; column < width; ++column) {
            host_input[static_cast<size_t>(row * width + column)] =
                static_cast<float>(row * 100 + column);
        }
    }

    float* device_source = nullptr;
    float* device_destination = nullptr;
    size_t pitch_bytes = 0;

    cudaError_t error = cudaMallocPitch(
        reinterpret_cast<void**>(&device_source), &pitch_bytes,
        row_bytes, static_cast<size_t>(height));
    if (error != cudaSuccess) {
        std::printf("cudaMallocPitch: %s\n", cudaGetErrorString(error));
        return 1;
    }

    error = cudaMemset2D(device_source, pitch_bytes, 0,
                         pitch_bytes, static_cast<size_t>(height));
    if (error == cudaSuccess) {
        error = cudaMemcpy2D(device_source, pitch_bytes,
                             host_input.data(), row_bytes,
                             row_bytes, static_cast<size_t>(height),
                             cudaMemcpyHostToDevice);
    }
    if (error == cudaSuccess) {
        error = cudaMalloc(reinterpret_cast<void**>(&device_destination),
                           total_bytes);
    }

    if (error == cudaSuccess) {
        const dim3 block(16, 4);
        const dim3 grid((width + 15) / 16, (height + 3) / 4);
        copy_rows_bad<<<grid, block>>>(device_source, device_destination,
                                       pitch_bytes, width, height);
        error = cudaGetLastError();
    }
    if (error == cudaSuccess) {
        error = cudaDeviceSynchronize();
    }
    if (error == cudaSuccess) {
        error = cudaMemcpy(host_output.data(), device_destination,
                           total_bytes, cudaMemcpyDeviceToHost);
    }

    if (error == cudaSuccess) {
        int mismatches = 0;
        for (int i = 0; i < width * height; ++i) {
            if (host_output[static_cast<size_t>(i)] !=
                host_input[static_cast<size_t>(i)]) {
                ++mismatches;
            }
        }
        std::printf("width=%d height=%d row_bytes=%zu pitch_bytes=%zu\n",
                    width, height, row_bytes, pitch_bytes);
        std::printf("expected[1][0]=100 actual[1][0]=%.1f mismatches=%d/%d\n",
                    host_output[static_cast<size_t>(width)], mismatches,
                    width * height);
    } else {
        std::printf("CUDA error: %s\n", cudaGetErrorString(error));
    }

    if (device_destination != nullptr) cudaFree(device_destination);
    if (device_source != nullptr) cudaFree(device_source);
    return error == cudaSuccess ? 0 : 2;
}
