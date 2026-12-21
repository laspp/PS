// informacije o napravi
// prevajanje:
//      module load CUDA
//      nvcc -o deviceInfo deviceInfo.cu
// izvajanje:
//      srun --partition=gpu --gpus=1 ./deviceInfo

#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <cuda.h>
#include "helper_cuda.h"

// vrne vrednost atributa naprave
static int getAttr(cudaDeviceAttr attr, int dev) {
    int value;
    checkCudaErrors(cudaDeviceGetAttribute(&value, attr, dev));
    return value;
}

int main(void) {
    int dev = 0;
    checkCudaErrors(cudaSetDevice(dev));

    cudaDeviceProp prop;
    checkCudaErrors(cudaGetDeviceProperties(&prop, dev));
    printf("\nDevice %d: %s\n", dev, prop.name);

    int major = getAttr(cudaDevAttrComputeCapabilityMajor, dev);
    int minor = getAttr(cudaDevAttrComputeCapabilityMinor, dev);
    int coresPerMP = _ConvertSMVer2Cores(major, minor);
    printf("  CUDA architecture:                             %s, %d.%d\n",
           _ConvertSMVer2ArchName(major, minor), major, minor);
    printf("\n");

    int gpuClock = getAttr(cudaDevAttrClockRate, dev);       // v kHz
    int memClock = getAttr(cudaDevAttrMemoryClockRate, dev); // v kHz
    int busWidth = getAttr(cudaDevAttrGlobalMemoryBusWidth, dev);
    printf("  GPU clock rate (MHz):                          %d\n", gpuClock / 1000);
    printf("  Memory clock rate (MHz):                       %d\n", memClock / 1000);
    printf("  Memory bus width (bits):                       %d\n", busWidth);
    printf("  Peak memory bandwidth (GB/s):                  %.0f\n",
           round(2.0 * memClock * (busWidth / 8.0) / 1.0e6));
    printf("\n");

    int mpCount = getAttr(cudaDevAttrMultiProcessorCount, dev);
    printf("  Number of MPs:                                 %d\n", mpCount);
    printf("  Number of cores per MP:                        %d\n", coresPerMP);
    printf("  Total number of cores:                         %d\n", mpCount * coresPerMP);
    printf("\n");

    printf("  Total amount of global memory (GB):            %.0f\n",
           round(prop.totalGlobalMem / 1073741824.0));
    printf("  Size of L2 cache (MB):                         %d\n",
           getAttr(cudaDevAttrL2CacheSize, dev) / 1024 / 1024);
    printf("  Total amount of shared memory per MP (kB):     %d\n",
           getAttr(cudaDevAttrMaxSharedMemoryPerMultiprocessor, dev) / 1024);
    printf("  Total amount of shared memory per block (kB):  %d\n",
           getAttr(cudaDevAttrMaxSharedMemoryPerBlock, dev) / 1024);
    printf("  Maximum number of registers per MP:            %d\n",
           getAttr(cudaDevAttrMaxRegistersPerMultiprocessor, dev));
    printf("  Maximum number of registers per block:         %d\n",
           getAttr(cudaDevAttrMaxRegistersPerBlock, dev));
    printf("\n");

    printf("  Maximum number of threads per MP:              %d\n",
           getAttr(cudaDevAttrMaxThreadsPerMultiProcessor, dev));
    printf("  Maximum number of threads per block:           %d\n",
           getAttr(cudaDevAttrMaxThreadsPerBlock, dev));
    printf("  Max number of blocks per MP:                   %d\n",
           getAttr(cudaDevAttrMaxBlocksPerMultiprocessor, dev));
    printf("  Warp size:                                     %d\n",
           getAttr(cudaDevAttrWarpSize, dev));
    printf("\n");

    printf("  Max dimension size of a thread block (x,y,z):  (%d,%d,%d)\n",
           getAttr(cudaDevAttrMaxBlockDimX, dev), getAttr(cudaDevAttrMaxBlockDimY, dev),
           getAttr(cudaDevAttrMaxBlockDimZ, dev));
    printf("  Max dimension size of a grid (x,y,z):          (%d,%d,%d)\n",
           getAttr(cudaDevAttrMaxGridDimX, dev), getAttr(cudaDevAttrMaxGridDimY, dev),
           getAttr(cudaDevAttrMaxGridDimZ, dev));

    return 0;
}
