#include <cuda_runtime.h>

#include <cstdio>
#include <vector>

constexpr int width = 1024;
constexpr int tile_width = 32;
constexpr int repeats = 30;

__global__ void transpose_bad(const float* input, float* output, int matrix_width)
{
    __shared__ float tile[tile_width][tile_width];

    const int tx = static_cast<int>(threadIdx.x);
    const int ty = static_cast<int>(threadIdx.y);
    const int input_x = static_cast<int>(blockIdx.x) * tile_width + tx;
    const int input_y = static_cast<int>(blockIdx.y) * tile_width + ty;

    tile[ty][tx] = input[input_y * matrix_width + input_x];
    __syncthreads();

    const int output_x = static_cast<int>(blockIdx.y) * tile_width + tx;
    const int output_y = static_cast<int>(blockIdx.x) * tile_width + ty;
    output[output_y * matrix_width + output_x] = tile[tx][ty];
}

int main()
{
    constexpr size_t elements = static_cast<size_t>(width) * width;
    const size_t bytes = elements * sizeof(float);

    std::vector<float> host_input(elements);
    std::vector<float> host_output(elements, -1.0F);
    for (size_t i = 0; i < elements; ++i) {
        host_input[i] = static_cast<float>(i % 251U);
    }

    float* device_input = nullptr;
    float* device_output = nullptr;
    cudaEvent_t start{};
    cudaEvent_t stop{};

    cudaError_t error = cudaMalloc(reinterpret_cast<void**>(&device_input),
                                   bytes);
    if (error == cudaSuccess) {
        error = cudaMalloc(reinterpret_cast<void**>(&device_output), bytes);
    }
    if (error == cudaSuccess) {
        error = cudaMemcpy(device_input, host_input.data(), bytes,
                           cudaMemcpyHostToDevice);
    }
    if (error == cudaSuccess) error = cudaEventCreate(&start);
    if (error == cudaSuccess) error = cudaEventCreate(&stop);

    const dim3 block(tile_width, tile_width);
    const dim3 grid(width / tile_width, width / tile_width);

    for (int i = 0; error == cudaSuccess && i < 5; ++i) {
        transpose_bad<<<grid, block>>>(device_input, device_output, width);
        error = cudaGetLastError();
    }
    if (error == cudaSuccess) error = cudaDeviceSynchronize();
    if (error == cudaSuccess) error = cudaEventRecord(start);

    for (int i = 0; error == cudaSuccess && i < repeats; ++i) {
        transpose_bad<<<grid, block>>>(device_input, device_output, width);
        error = cudaGetLastError();
    }
    if (error == cudaSuccess) error = cudaEventRecord(stop);
    if (error == cudaSuccess) error = cudaEventSynchronize(stop);

    float total_ms = 0.0F;
    if (error == cudaSuccess) {
        error = cudaEventElapsedTime(&total_ms, start, stop);
    }
    if (error == cudaSuccess) {
        error = cudaMemcpy(host_output.data(), device_output, bytes,
                           cudaMemcpyDeviceToHost);
    }

    if (error == cudaSuccess) {
        int mismatches = 0;
        for (int row = 0; row < width; ++row) {
            for (int column = 0; column < width; ++column) {
                const float expected =
                    host_input[static_cast<size_t>(column) * width + row];
                const float actual =
                    host_output[static_cast<size_t>(row) * width + column];
                if (actual != expected) ++mismatches;
            }
        }
        std::printf("matrix=%dx%d tile=%dx%d shared_bytes=%zu\n",
                    width, width, tile_width, tile_width,
                    sizeof(float) * tile_width * tile_width);
        std::printf("repeats=%d total_ms=%.3f average_ms=%.6f mismatches=%d\n",
                    repeats, total_ms, total_ms / repeats, mismatches);
    } else {
        std::printf("CUDA error: %s\n", cudaGetErrorString(error));
    }

    if (stop != nullptr) cudaEventDestroy(stop);
    if (start != nullptr) cudaEventDestroy(start);
    if (device_output != nullptr) cudaFree(device_output);
    if (device_input != nullptr) cudaFree(device_input);
    return error == cudaSuccess ? 0 : 2;
}
