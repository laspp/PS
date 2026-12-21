# Grafične procesne enote [IPP:6.1-6.3]

## Uvod

- industrija računalniških iger je na prelomu tisočletja botrovala razvoju izjemno zmogljivih grafičnih procesnih enot
- grafične procesne enote (GPE) ali grafični pospeševalniki
  - imajo lastne procesorje in pomnilnike
  - primarno namenjene upodabljanju slik
  - grafične naloge opravijo hitreje od centralnih procesnih enot
  - 2D pospeševanje:
    - operacije: bit-blit (*angl.* bit block transfer, ni utripanja pri premikanju objektov), risanje črt, barvanje, rezanje nevidnih delov slike, ...
  - 3D pospeševanje:
    - operacije: geometrijske transformacije (rotacije, perspektiva), nevidni robovi, barvanje, osvetlitev, teksture, senčenje, generiranje slike ...
    - senčilniki vozlišč in senčilniki slikovnih točk
    - obremenitev obeh vrst senčilnikov je pri različnih prizorih različna
    - razvijejo univerzalne senčilnike
      - arhitektura Nvidia CUDA – Compute Unified Device Architecture
      - Nvidia GeForce 8800 GTX je prva naprava z arhitekturo CUDA
- v začetku tisočletja so se pojavili prvi poskusi uporabe grafičnih procesnih enot za računanje problemov, ki niso neposredno povezani z računalniško grafiko
- splošno-namensko računanje na grafičnih procesnih enotah (*angl.* general-purpose computing on graphics processing units, GPGPU)
- na začetku samo programski vmesniki za delo z grafiko (Direct3D, OpenGL)
  - pretvarjanje splošnih operacij v grafične operacije nad slikovnimi točkami, vozlišči, trikotniki
  - algoritmi postanejo nepotrebno kompleksni in nepregledni
- proizvajalci grafičnih procesnih enot na njih podprejo tudi operacije v plavajoči vejici in druge
  - programiranje GPE postane podobno programiranju CPE
- programski vmesniki
  - CUDA (Nvidia)
    - omejena samo na GPE od Nvidia
    - ni potrebe po konfiguraciji strojne opreme
  - OpenCL (skupina Khronos)
    - zelo splošen, podpira GPE, vezja FPGA in čipe za digitalno procesiranje signalov (DSP)
    - prenosljivost ima svojo ceno – vsak program vključuje veliko programske kode za inicializacijo in preverjanje ustreznosti sistema
- programski model
  - precej drugačen od programskega modela CPE
  - kodo moramo v veliki meri napisati na novo
  - ustvarimo ogromno niti
  - razvrščevalnik niti dinamično razvršča na strojno opremo

## Arhitektura

### GPE in CPE

- CPE
  - kompleksna kontrolna enota (analiza programskega toka)
  - velik predpomnilnik
  - optimiziran za zaporedno izvajanje
  - boljši od GPE pri problemih, kjer prihaja do pogoste divergence programskega toka: vejitve, rekurzija, operacije na grafih
- GPE so računsko zelo zmogljive naprave
  - poudarek na vzporednosti (ločeno računanje slikovnih točk)
  - veliko enostavnih aritmetično-logičnih enot (ALE) na račun kontrolnih enot in predpomnilnika
  - zakrivanje latence pri dostopu do pomnilnika
  - odlične za močno vzporedne probleme – vzporedni podatkovni tokovi, matrične operacije

    <img src="slike/silicij.png" width="75%" />

### Hierarhična zasnova procesorjev

- računska enota
  - *angl.* compute unit, streaming multiprocessor – SM, SIMD engine
  - podobno kot jedro na CPE
  - svoj nabor ukazov
  - zgrajena je iz množice procesnih elementov in specializiranih izvajalnih enot ter kontrolnih enot

  - glavni elementi računske enote

    - procesni element
      - *angl.* processing elements – PE, streaming processor – SP, core, ALU
      - podobna vloga kot ALE na CPE
      - koncept SIMD (*angl.* single instruction multiple data)

    - specializirane izvajalne enote
      - posebne funkcije (*angl.* special function units)
      - enote za celoštevilsko računanje, računanje v enojni in dvojni natančnosti, računanje v polovični in nižjih natančnostih
      - tenzorska jedra
      - prevzem in shranjevanje operandov (*angl.* load/store units)

    - kontrolna enota nadzira več procesnih elementov
      - prevzem in dekodiranje ukazov
      - nima naprednih funkcij analize ukaznega toka
      - zakrivanje latence dostopa do pomnilnika z dobrim razvrščanjem ogromne množice niti
      - razvrščanje niti na procesne elemente (*angl.* warp scheduler)

<img src="slike/racunske-enote.png" width="100%" />

*Vir: dokumenti na spletnih straneh [Nvidia](https://www.nvidia.com/)*

### Hierarhična zasnova pomnilnikov

- računska enota
  - zasebni pomnilnik (*angl.* private memory) imenovan tudi registri (*angl.* register file)
    - 32-bitni registri
    - razdeljen med procesne elemente
    - vsaka nit dobi svoj delež
    - prevajalnik za lokalne spremenljivke uporabi registre
    - če registrov zmanjka, uporabi del globalnega pomnilnika!
    - dostopni čas: 1 cikel
  - L1 predpomnilnik in skupni pomnilnik (*angl.* shared memory)
    - vnaprej določimo razmerje med L1 predpomnilnikom in skupnim pomnilnikom
    - preko skupnega pomnilnika si niti izmenjujejo podatke
    - dostopni čas: 1–32 ciklov
- naprava
  - predpomnilnik L2
    - skupen vsem računskim enotam
    - z njim naprava upravlja samodejno
  - globalni pomnilnik
    - za izmenjevanje podatkov s CPE
    - računske enote lahko berejo in pišejo
    - prenaša se v segmentih po 32 bajtov; vrstica predpomnilnika L1 ima 128 bajtov (4 segmente)
    - dostopni čas: ~500 ciklov
  - pomnilnik konstant
    - za izmenjevanje podatkov s CPE
    - računske enote lahko samo berejo
    - majhen, vendar predpomnjen in zato ob zadetkih v predpomnilniku zelo kratki dostopni časi

    <img src="slike/naprava-zgradba.png" width="90%" />

## Heterogeni sistem

- poleg CPE vsebuje enega ali več pospeševalnikov
- CPE pravimo gostitelj (*angl.* host), pospeševalniku pa naprava (*angl.* device)
- naprava je z gostiteljem običajno povezana preko hitrega vodila
- razbremenjevanje glavnega procesorja (*angl.* offload)
- programi za heterogene sisteme so sestavljeni iz dveh delov
  - zaporedne kode na gostitelju
    - zaznavanje naprave (1)
    - prevajanje (2) in prenos programa na napravo (3)
    - prenos podatkov na napravo (4)
    - sproži izvajanje programa na napravi (5)
    - prenos podatkov nazaj na gostitelja (7)
  - vzporedno izvajanje kode na napravi (6)
    - ščepec ali jedro (*angl.* kernel)
    - kodo izvaja vsaka nit
- asinhrono izvajanje
  - ko gostitelj sproži izvajanje ščepca, lahko nadaljuje z izvajanjem svojega programa
  - izvajanje ščepca se lahko prekriva s prenašanjem podatkov med napravo in gostiteljem

    <img src="slike/izvajalni-model.png" width="50%" />

## Izvajalni model

- poudarek na podatkovnem paralelizmu
- izvajati želimo ogromno število niti, tako bodo vedno na voljo niti, ki so pripravljene na izvajanje – zakrivanje latence dostopa do glavnega pomnilnika
- hierarhična organizacija niti
  - sledi hierarhični arhitekturi procesorjev in pomnilnikov: mreža niti, blok niti in snop niti
  - mreža niti (*angl.* grid)
    - sestavljena je iz blokov niti
    - vse niti izvajajo isto programsko kodo
  - blok niti (*angl.* block)
    - bloke niti na računske enote razvršča glavni razvrščevalnik na napravi
    - vse niti v bloku se izvajajo na isti računski enoti
    - na isti računski enoti se hkrati lahko izvaja več različnih blokov niti, število je omejeno z arhitekturo GPE
    - blok niti se na računski enoti izvaja neodvisno od ostalih blokov
    - vrstni red izvajanja blokov ni podan: predvideti moramo, da se bloki lahko izvajajo zaporedno
    - blok niti se na računski enoti izvaja, dokler z izvajanjem ne zaključijo vse niti v bloku
    - niti v bloku si lahko izmenjujejo podatke preko skupnega pomnilnika
    - niti v bloku lahko sinhroniziramo (pregrada)
  - snop niti (*angl.* warp)
    - predstavlja manjšo skupino niti v bloku z zaporednimi indeksi (32 pri Nvidia GPE)
    - snop je osnovna enota, s katero upravlja računska enota
    - niti v snopu izvajajo isti ukaz
      - koncept SIMT (*angl.* single instruction multiple threads)
      - vsaka nit ima svoj programski števec in zasebne registre, zato se niti lahko neodvisno vejijo in izvajajo
      - izvajanje niti v snopu je učinkovito, če vse hkrati izvajajo isti ukaz
      - če niti v snopu vejijo, se začnejo izvajati zaporedno, dokler se vse ne vrnejo na isti ukaz
    - preklapljanje med snopi
      - če snop ni pripravljen (branje ali pisanje operandov v pomnilnik), lahko razvrščevalnik da v izvajanje drug razpoložljiv snop iz katerega koli bloka, ki se izvaja na računski enoti
      - pri preklapljanju ni režijskih stroškov
        - strojni viri (pomnilniki, registri) so enakomerno razdeljeni med vse niti na računski enoti
        - stanje snopa je ves čas na voljo, ob preklapljanju zato ni potrebe po shranjevanju in restavriranju registrov
- dostop do glavnega pomnilnika
  - podatki iz glavnega pomnilnika se prenašajo v segmentih po 32 bajtov
  - če niti iz istega snopa berejo zaporedne 4-bajtne podatke, snop prebere 128 bajtov v štirih segmentih (združen dostop, *angl.* coalesced access)
  - prenese se cel segment, tudi podatki v njem, ki jih ni zahtevala nobena nit, s čimer se zmanjša efektivna prepustnost
  - če niti dostopajo do podatkov, raztresenih po pomnilniku, potrebujemo do 32 segmentov
- omejitve V100S (na drugih napravah so lahko drugačne)
  - največje število niti v bloku (1024)
  - največje število niti na eni računski enoti (2048)
  - največje število blokov na eni računski enoti (32)
  - število niti v snopu (32)
  - največje število snopov na eni računski enoti (64)
  - največje število registrov na nit (255)
  - velikost skupnega pomnilnika za računsko enoto (96 kB)
  - velikost skupnega pomnilnika za blok (48 kB)

- lastnosti naprave
  - poizvedba o trenutnem stanju naprave v sistemu

    ```bash
    srun --partition=gpu --gpus=1 nvidia-smi --query
    ```

  - program za izpis podatkov o napravi: [naprava.c](koda/naprava.c)

  - primer izpisa

    ```text
    Device 0: Tesla V100S-PCIE-32GB
      CUDA Architecture:                             Volta, 7.0

      GPU clock rate (MHz):                          1597
      Memory clock rate (MHz):                       1107
      Memory bus width (bits):                       4096
      Peak memory bandwidth (GB/s):                  1134

      Number of MPs:                                 80
      Number of cores per MP:                        64
      Total number of cores:                         5120

      Total amount of global memory (GB):            32
      Total amount of shared memory per MP (kB):     96
      Total amount of shared memory per block (kB):  48
      Size of L2 cache in MB:                        6
      Maximum number of registers per MP:            65536
      Total number of registers per block:           65536

      Maximum number of threads per MP:              2048
      Maximum number of threads per block:           1024
      Maximum number of blocks per MP:               32
      Warp size:                                     32

      Max dimension of a thread block (x,y,z):      (1024, 1024, 64)
      Max dimension of a grid (x,y,z):              (2147483647, 65535, 65535)
    ```
