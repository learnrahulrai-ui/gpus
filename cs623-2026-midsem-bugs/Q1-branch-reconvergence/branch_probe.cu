#include <cuda_runtime.h>

__global__ void exam_branch(int *x)
{
    const int i = static_cast<int>(threadIdx.x);
    if (i < 32) {
        if (x[i] < 0) {
            ++x[i];
        } else if (x[i] < 10) {
            x[i] += 10;
        } else {
            --x[i];
        }
    }
}

int main()
{
    int host_x[32];
    for (int i = 0; i < 32; ++i) {
        host_x[i] = (i % 3 == 0) ? -1 : ((i % 3 == 1) ? 5 : 10);
    }

    int *device_x = nullptr;
    if (cudaMalloc(&device_x, 32 * sizeof(int)) != cudaSuccess) return 1;
    cudaError_t error = cudaMemcpy(device_x, host_x, 32 * sizeof(int),
                                   cudaMemcpyHostToDevice);
    if (error == cudaSuccess) {
        exam_branch<<<1, 32>>>(device_x);
        error = cudaGetLastError();
    }
    if (error == cudaSuccess) error = cudaDeviceSynchronize();
    cudaFree(device_x);
    return error == cudaSuccess ? 0 : 2;
}
