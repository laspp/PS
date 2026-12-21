// zagon ščepca na GPE
// prevajanje:
//      module load CUDA
//      nvcc -o hello hello.cu
// izvajanje:
//      srun --partition=gpu --gpus=1 ./hello

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <cuda.h>
#include "helper_cuda.h"

// ščepec: vsaka nit izpiše sporočilo in svoj indeks
__global__ void hello(const char *message) {
    printf("%s (blok %d, nit %d)\n", message, blockIdx.x, threadIdx.x);
}

int main(void) {
    // pripravimo sporočilo na gostitelju
    const char *msgHost = "Hello from the GPU!";
    size_t msgLen = strlen(msgHost) + 1;

    // rezerviramo pomnilnik na napravi
    char *msgDev;
    checkCudaErrors(cudaMalloc((void **)&msgDev, msgLen));

    // prenesemo sporočilo na napravo
    checkCudaErrors(cudaMemcpy(msgDev, msgHost, msgLen, cudaMemcpyHostToDevice));

    // določimo velikost mreže in bloka
    dim3 gridSize(1, 1, 1);
    dim3 blockSize(1, 1, 1);

    // zaženemo ščepec na napravi
    hello<<<gridSize, blockSize>>>(msgDev);
    checkCudaErrors(cudaGetLastError());      // napaka ob zagonu ščepca
    checkCudaErrors(cudaDeviceSynchronize()); // počakamo, da se ščepec izvede

    // sprostimo pomnilnik na napravi
    checkCudaErrors(cudaFree(msgDev));
    return 0;
}
