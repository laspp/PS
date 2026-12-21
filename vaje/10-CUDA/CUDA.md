# Programiranje grafičnih procesnih enot CUDA

Na gruči Arnes je na voljo več vozlišč z računskimi karticami Nvidia [V100](https://www.nvidia.com/en-us/data-center/v100/) in [H100](https://www.nvidia.com/en-us/data-center/h100/).

Primer zagona programa `nvidia-smi` (*nvidia system management interface*) na gruči. Program izpiše podatke o računskih karticah, ki so na voljo na danem računskem vozlišču. V rezervaciji `fri` se nahaja eno računsko vozlišče s karticami V100. Pri zaganjanju tako lahko uporabite rezervacijo:
```Bash
$ srun --reservation=fri --partition=gpu --gpus=1 nvidia-smi --query
```

Programe za grafične procesne enote bomo pisali v programskem jeziku C z razširitvami CUDA. Izvorno kodo shranimo v datoteke s končnico `.cu`, ki jih prevedemo s prevajalnikom `nvcc`. Ta kodo za gostitelja (CPE) preda sistemskemu prevajalniku za C, kodo za napravo (GPE) pa prevede sam.

## Priprava okolja na gruči Arnes

Na gruči naložimo modul s prevajalnikom in knjižnicami CUDA:
```Bash
$ module load CUDA
```
Preverimo, ali prevajalnik deluje:
```Bash
$ nvcc --version
```

## Izpis informacij o napravi CUDA

Vzamemo kodo iz [primera](./koda/deviceInfo/deviceInfo.cu) in datoteko z glavo [helper_cuda.h](./koda/deviceInfo/helper_cuda.h) ter ju prenesemo v poljubno mapo na gruči. Program s funkcijama `cudaGetDeviceProperties` in `cudaDeviceGetAttribute` poizve po lastnostih naprave, ime arhitekture in število jeder.

Program prevedemo:
```Bash
$ nvcc -o deviceInfo deviceInfo.cu
```
in poženemo:
```Bash
$ srun --reservation=fri --partition=gpu --gpus=1 ./deviceInfo
```

## Zagon funkcije na GPE

Vzamemo datoteki [hello.cu](./koda/helloCuda/hello.cu) in [helper_cuda.h](./koda/helloCuda/helper_cuda.h) ter ju prenesemo v poljubno mapo. Datoteka vsebuje ščepec `hello`, ki izpiše sporočilo, in funkcijo `main`, ki ščepec zažene na GPE.

Ščepec je funkcija, označena s predpono `__global__`. Kliče jo gostitelj, izvaja pa se na napravi:
```C
__global__ void hello(const char *message) {
    printf("%s (blok %d, nit %d)\n", message, blockIdx.x, threadIdx.x);
}
```

Ščepec lahko dostopa le do pomnilnika naprave, zato moramo sporočilo najprej prenesti na GPE. Funkcija `main` naredi naslednje korake:
```C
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
```
- `cudaMalloc` rezervira pomnilnik na napravi, `cudaFree` pa ga sprosti.
- `cudaMemcpy` prenaša podatke med pomnilnikom gostitelja in naprave. Zadnji argument določa smer prenosa (`cudaMemcpyHostToDevice` ali `cudaMemcpyDeviceToHost`).
- Tip `dim3` opisuje organizacijo niti: `gridSize` pove število blokov v mreži, `blockSize` pa število niti v bloku, v treh dimenzijah.
- Ščepec zaženemo s posebno sintakso `ime<<<mreža, blok>>>(argumenti)`. Zagon je asinhron: funkcija se vrne takoj, ščepec pa se izvaja na napravi. S klicem `cudaDeviceSynchronize` počakamo, da se izvajanje konča.

Program prevedemo:
```Bash
$ nvcc -o hello hello.cu
```
in poženemo:
```Bash
$ srun --reservation=fri --partition=gpu --gpus=1 ./hello
```

Poskusite spremeniti velikost mreže in bloka, na primer na `dim3 gridSize(2, 1, 1)` in `dim3 blockSize(4, 1, 1)`, ter opazujte izpis.

## Domača naloga 8

Vaša naloga je napisati program v programskem jeziku C, ki bo s pomočjo filtriranja z mediano na GPE odstranil šum iz slike. Rešitev (izvorno kodo in navodila za prevajanje) v obliki datoteke zip oddajte preko [spletne učilnice](https://ucilnica.fri.uni-lj.si/mod/assign/view.php?id=61226).

[Filtriranje z mediano](https://en.wikipedia.org/wiki/Median_filter) je postopek za odstranjevanje šuma v signalih. Pogosto se uporablja za predprocesiranje slik za nadaljnje analize ali za izboljšanje vizualne kakovosti. Njegova prednost je, da ohranja robove in podrobnosti v slikah. Osnovna ideja je zamenjati vrednost posamezne slikovne točke z mediano vrednosti točk v njeni okolici. Tipično se uporablja okno velikosti 3x3 ali 5x5 slikovnih točk.

Zašumljena slika             |  Slika po filtriranju z mediano
:-------------------------:|:-------------------------:
![](lenna-noisy.png)  |  ![](lenna-filtered.png)

## Postopek

* Filtriranje z mediano bomo zaradi enostavnosti izvajali nad sivinskimi slikami. Če slika ni sivinska, jo najprej pretvorimo v sivinsko. Primer, kako to naredimo v C, najdete [tukaj](./koda/imageCp/imageCp.cu).

* Izberemo velikost okna (3x3), ki določa območje sosednjih slikovnih točk okoli ciljne slikovne točke.

* Preberemo vse vrednosti slikovnih točk znotraj okna in jih uredimo po velikosti.

* Mediano izračunamo tako, da vzamemo srednjo vrednost urejenega seznama. V primeru okna velikosti 3x3 imamo v seznamu 9 vrednosti. Srednja vrednost se nahaja na indeksu 4.

* Vrednost centralne slikovne točke nadomestimo z mediano.

![](postopek.png)          | 
:-------------------------:|
Postopek izračuna nove vrednosti ciljne slikovne točke   | 

* Postopek ponovimo za vse slikovne točke.

V primeru robnih slikovnih točk, kjer nimamo na voljo vseh sosedov, obstaja več možnih pristopov. Najbolj običajen je, da za vrednosti slikovnih točk zunaj robov slike uporabimo kar najbližjo vrednost znotraj slike.

![](robovi.png)

## Branje in pisanje slik

Za branje in pisanje slik uporabite knjižnico [stb](https://github.com/nothings/stb). Knjižnica je sestavljena iz samostojnih datotek z glavami, zato je ni treba nameščati. Potrebujemo datoteki `stb_image.h` (branje) in `stb_image_write.h` (pisanje), ki ju najdete v mapi s [primerom](./koda/imageCp/). Celoten primer, ki sliko prebere, jo prenese na GPE, tam prepiše v izhodno sliko in rezultat zapiše v datoteko, najdete [tukaj](./koda/imageCp/imageCp.cu). 

## Filtriranje z mediano na GPE

Filtriranje izvedite na grafični procesni enoti s pomočjo ogrodja CUDA. Pri tem je potrebno narediti naslednje korake:
 - Branje vhodne slike iz datoteke v pomnilnik gostitelja in pretvorba v sivinsko sliko (`stbi_load`).
 - Rezervacija pomnilnika za podatkovne strukture na gostitelju (CPE) in napravi (GPE), torej prostor za vhodno in izhodno sliko (`malloc`, `cudaMalloc`).
 - Prenos vhodne slike iz pomnilnika gostitelja na napravo (`cudaMemcpy`).
 - Nastavitev organizacije niti: število blokov niti in število niti na blok (`dim3`). Uporabite 2D organizacijo niti, saj se najbolj prilega problemu, ki ga rešujemo. Pri nastavljanju organizacije niti moramo upoštevati tudi, kako bomo delo razdelili med niti. Uporabite pristop, pri katerem ena nit izračuna vrednost ene izhodne slikovne točke.
 - Zagon ščepca, ki izračuna izhodno sliko (`ime<<<mreža, blok>>>(...)`).
 - Prenos izhodne slike iz pomnilnika naprave v pomnilnik gostitelja (`cudaMemcpy`).
 - Zapis izhodne slike v datoteko (`stbi_write_png`).
 - Sprostitev pomnilnika na napravi in gostitelju (`cudaFree`, `free`, `stbi_image_free`).

Za izhodišče lahko uporabite priloženo [kodo](./koda/imageCp/imageCp.cu). Pri iskanju mediane je potrebno urediti vrednosti slikovnih točk znotraj okna po velikosti. Poslužite se lahko poljubnega algoritma za urejanje, pri tem upoštevajte, da je seznam vrednosti za urejanje majhen (9 števil).

**Rok za oddajo: 21. 12. 2026**
