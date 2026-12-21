// kopiranje sivinske slike na GPE
// prevajanje:
//      module load CUDA
//      nvcc -o imageCp imageCp.cu
// izvajanje:
//      srun --partition=gpu --gpus=1 ./imageCp lenna-noisy.png lenna-out.png

#include <stdio.h>
#include <stdlib.h>
#include <cuda.h>
#include "helper_cuda.h"

// knjižnici stb za branje in pisanje slik (https://github.com/nothings/stb)
#define STB_IMAGE_IMPLEMENTATION
#include "stb_image.h"
#define STB_IMAGE_WRITE_IMPLEMENTATION
#include "stb_image_write.h"

// ščepec: vhodno sliko prepiše v izhodno
__global__ void process(const unsigned char *imgIn, unsigned char *imgOut, int width, int height) {
    for (int i = threadIdx.y + blockIdx.y * blockDim.y; i < height; i += blockDim.y * gridDim.y) {
        for (int j = threadIdx.x + blockIdx.x * blockDim.x; j < width; j += blockDim.x * gridDim.x) {
            int ipx = i * width + j;
            imgOut[ipx] = imgIn[ipx];
        }
    }
}

int main(int argc, char *argv[]) {
    if (argc != 3) {
        fprintf(stderr, "Uporaba: %s vhodna.png izhodna.png\n", argv[0]);
        return EXIT_FAILURE;
    }
    const char *inputImageStr = argv[1];
    const char *outputImageStr = argv[2];

    // preberemo sliko; zadnji argument zahteva en kanal, zato stb
    // barvno sliko samodejno pretvori v sivinsko
    int width, height, channels;
    unsigned char *imgInHost = stbi_load(inputImageStr, &width, &height, &channels, 1);
    if (imgInHost == NULL) {
        fprintf(stderr, "Napaka pri branju slike %s: %s\n", inputImageStr, stbi_failure_reason());
        return EXIT_FAILURE;
    }
    printf("Read image %s (%dx%d, %d channels)\n", inputImageStr, width, height, channels);

    size_t size = (size_t)width * height * sizeof(unsigned char);

    // rezerviramo pomnilnik na gostitelju za izhodno sliko
    unsigned char *imgOutHost = (unsigned char *)malloc(size);
    if (imgOutHost == NULL) {
        fprintf(stderr, "Napaka pri rezervaciji pomnilnika\n");
        return EXIT_FAILURE;
    }

    // rezerviramo pomnilnik na napravi za vhodno in izhodno sliko
    unsigned char *imgInDevice, *imgOutDevice;
    checkCudaErrors(cudaMalloc((void **)&imgInDevice, size));
    checkCudaErrors(cudaMalloc((void **)&imgOutDevice, size));

    // prenesemo vhodno sliko na napravo
    checkCudaErrors(cudaMemcpy(imgInDevice, imgInHost, size, cudaMemcpyHostToDevice));

    // določimo velikost mreže in bloka
    dim3 blockSize(1, 1, 1);
    dim3 gridSize(1, 1, 1);

    // zaženemo ščepec na napravi
    process<<<gridSize, blockSize>>>(imgInDevice, imgOutDevice, width, height);
    checkCudaErrors(cudaGetLastError());

    // prenesemo izhodno sliko nazaj na gostitelja
    checkCudaErrors(cudaMemcpy(imgOutHost, imgOutDevice, size, cudaMemcpyDeviceToHost));

    // zapišemo izhodno sliko v datoteko
    if (!stbi_write_png(outputImageStr, width, height, 1, imgOutHost, width)) {
        fprintf(stderr, "Napaka pri zapisu slike %s\n", outputImageStr);
        return EXIT_FAILURE;
    }
    printf("Image saved to %s\n", outputImageStr);

    // sprostimo pomnilnik
    checkCudaErrors(cudaFree(imgInDevice));
    checkCudaErrors(cudaFree(imgOutDevice));
    stbi_image_free(imgInHost);
    free(imgOutHost);
    return 0;
}
