# Programski vmesnik CUDA [IPP:6.4-6.7]

- ščepec ali jedro predstavlja kodo, ki se izvaja na GPE
- ščepec napišemo kot zaporedni program
- programski vmesnik poskrbi za prevajanje in prenos ščepca na napravo
- ščepec izvaja vsaka nit posebej na svojih podatkih

## Hierarhična organizacija niti

- mreža niti
  - vse niti v mreži izvajajo isti ščepec
  - niti v mreži si delijo globalni pomnilnik na GPE
  - mreža je sestavljena iz blokov niti
- blok niti
  - vse niti v bloku se izvajajo na isti računski enoti
  - preko skupnega pomnilnika lahko izmenjujejo podatke in se sinhronizirajo
- nit
  - zaporedno izvaja ščepec na svojih podatkih
  - uporablja zasebni pomnilnik
  - z nitmi v bloku si deli skupni pomnilnik
  - lahko dostopa do globalnega pomnilnika in pomnilnika konstant

## Označevanje niti

- 1D, 2D ali 3D oštevilčenje
- število dimenzij izberemo glede na naravo problema
- CUDA C podpira množico spremenljivk, ki odražajo organizacijo niti
  - `threadIdx.x`, `threadIdx.y`, `threadIdx.z`
  - `blockIdx.x`, `blockIdx.y`, `blockIdx.z`
  - `blockDim.x`, `blockDim.y`, `blockDim.z`
  - `gridDim.x`, `gridDim.y`, `gridDim.z`
- niti se v snope združujejo najprej po dimenziji `x`, potem `y` in nazadnje `z`
- globalni indeks niti pri 1D oštevilčenju: `gid = blockDim.x * blockIdx.x + threadIdx.x`

<img src="slike/organizacija-niti.png" width="70%" />

## Ščepec ali jedro

- ščepec ali jedro je koda, ki jo zaženemo na gostitelju, izvaja pa se na napravi
- ščepec napišemo kot funkcijo, ki ji pred deklaracijo dodamo ključno besedo `__global__`
- ščepec ne vrača vrednosti
- primer ščepca

    ```C
    __global__ void pozdrav(void) {
        printf("Hello from thread %d.%d!\n", blockIdx.x, threadIdx.x);
    }
    ```

- ščepec lahko kliče tudi druge funkcije na napravi, ki jih označimo s ključno besedo `__device__`

## Programski vmesnik jezika C

### Klic ščepca

- ščepec zaženemo na gostitelju, kjer med ime in argumente vrinemo trojne trikotne oklepaje
- med trojne trikotne oklepaje vpišemo organizacijo niti v mreži – število blokov in število niti v vsaki dimenziji
- za opis večdimenzionalne organizacije niti jezik CUDA C ponuja strukturo `dim3`

    ```C
    dim3 gridSize(numBlocks, 1, 1);
    dim3 blockSize(numThreads, 1, 1);
    pozdrav<<<gridSize, blockSize>>>();
    cudaDeviceSynchronize();
    ```
- gostitelj po klicu ščepca takoj nadaljuje z izvajanjem svojega programa, na zaključek ščepca počaka s klicem funkcije `cudaDeviceSynchronize()`

### Prvi program na grafičnem pospeševalniku

- [pozdrav-gpe.cu](koda/pozdrav-gpe.cu)
- naložimo modul: `module load CUDA`
- kodo prevedemo s prevajalnikom za CUDA C: `srun --partition=gpu --gpus=1 nvcc -o pozdrav-gpe pozdrav-gpe.cu`
- zaženemo program: `srun --partition=gpu --gpus=1 ./pozdrav-gpe 2 4`
- napake pri klicih funkcij CUDA preverjamo z makrom `checkCudaErrors` iz datoteke [helper_cuda.h](koda/helper_cuda.h)

### Rezervacija pomnilnika in prenašanje podatkov

- gostitelj ima dostop samo do globalnega pomnilnika in pomnilnika konstant na napravi

#### Eksplicitno prenašanje podatkov

- na gostitelju pomnilnik rezerviramo s funkcijo `malloc` in vanj vpišemo podatke
- globalni pomnilnik na napravi rezerviramo s klicem funkcije
  
  ```C
  cudaError_t cudaMalloc(void** dPtr, size_t count)
  ```

  - funkcija rezervira `count` bajtov v globalnem pomnilniku naprave in naslov zapiše v kazalec, na katerega kaže `dPtr`
- za prenašanje podatkov med globalnim pomnilnikom naprave in pomnilnikom gostitelja uporabimo funkcijo
  
  ```C
  cudaError_t cudaMemcpy(void* dst, const void* src, size_t count, cudaMemcpyKind kind)
  ```

  - funkcija kopira `count` bajtov z naslova `src` na naslov `dst` v smeri, določeni s `kind`, ki je 
    - za prenos podatkov z gostitelja na napravo `cudaMemcpyHostToDevice` in
    - za prenos podatkov z naprave na gostitelja `cudaMemcpyDeviceToHost`
  - funkcija je blokirajoča – izvajanje programa se nadaljuje šele po končanem prenosu podatkov
- pomnilnik na napravi sprostimo s klicem funkcije

  ```C
  cudaError_t cudaFree(void *devPtr)
  ```

- pomnilnik na gostitelju sprostimo s klicem funkcije `free`

#### Enotni pomnilnik

- novejše različice CUDA podpirajo enotni pomnilnik
- prenos podatkov izvaja CUDA po potrebi
- programer ima manj nadzora, prenašanje po potrebi je lahko precej počasnejše od eksplicitnega
- enotni pomnilnik rezerviramo s klicem funkcije

  ```C
  cudaError_t cudaMallocManaged(void **hdPtr, size_t count)
  ```

- enotni pomnilnik sprostimo s klicem funkcije

  ```C
  cudaError_t cudaFree(void *hdPtr)
  ```

