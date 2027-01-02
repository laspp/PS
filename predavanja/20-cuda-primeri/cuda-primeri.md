# CUDA – primeri programov [IPP:6.8-6.14]

## Primer: računanje razlike vektorjev

- imamo vektorja $\mathbf{a}=(a_0, \ldots, a_{N-1})$ in $\mathbf{b}=(b_0, \ldots, b_{N-1})$
- razlika med njima je enaka $\mathbf{c} = \mathbf{a} - \mathbf{b}$

- [razlika-l1.cu](koda/razlika/razlika-l1.cu)
  - gostitelj
    - preberemo argumente iz ukazne vrstice
    - rezerviramo pomnilnik za vektorje na gostitelju (`ha`, `hb`, `hc`)
    - nastavimo vrednosti vektorjev na gostitelju
    - rezerviramo pomnilnik za vektorje na napravi (`da`, `db`, `dc`)
    - prenesemo vektorja $\mathbf{a}$ in $\mathbf{b}$ z gostitelja na napravo
    - na napravi zaženemo ščepec, ki izračuna razliko $\mathbf{c}$
    - prenesemo vektor $\mathbf{c}$ z naprave na gostitelja
    - preverimo rezultat
    - sprostimo pomnilnik na napravi
    - sprostimo pomnilnik na gostitelju
  - naprava
    - vsaka nit izračuna razliko para istoležnih elementov v vektorjih $\mathbf{a}$ in $\mathbf{b}$
    - indeks niti določa, kateri par elementov obdela posamezna nit
    - slaba rešitev: indeks lahko presega velikost tabele
- [razlika-l2.cu](koda/razlika/razlika-l2.cu)
  - preverimo velikost tabele
  - še vedno podpora za samo en blok niti
- [razlika-l3.cu](koda/razlika/razlika-l3.cu)
  - podpora za več blokov
  - napačen rezultat, če je elementov več kot niti
- [razlika-l4.cu](koda/razlika/razlika-l4.cu)
  - pravilna rešitev
  - število blokov določa uporabnik ali jih izračunamo iz dolžin vektorjev in števila niti v bloku
- [razlika-e4.cu](koda/razlika/razlika-e4.cu)
  - rešitev z enotnim pomnilnikom

## Primer: razdalja med vektorjema

- imamo vektorja $\mathbf{a}=(a_0, \ldots, a_{N-1})$ in $\mathbf{b}=(b_0, \ldots, b_{N-1})$
- razdalja med njima je enaka

  $$\mathrm{dist} = \sqrt{\sum_{i=0}^{N-1} (a_i - b_i)^2 }$$

- [razdalja-g.cu](koda/razdalja/razdalja-g.cu)
  - nadgradimo program za računanje razlik – razlike med elementi vektorjev na napravi še kvadriramo
  - zaporedno seštevanje vseh kvadratov in koren vsote izvedemo na gostitelju

- [razdalja-ls.cu](koda/razdalja/razdalja-ls.cu)
  - naprava
    - izračunamo vsote kvadratov za vsak blok niti
    - uporabimo skupni pomnilnik, rezerviramo ga statično: `__shared__ float part[1024];`
    - niti kvadrate razlik shranijo v skupni pomnilnik
    - ko vse niti izračunajo svoje kvadrate, naredimo pregrado (`__syncthreads()`)
    - na koncu delno vsoto kvadratov za blok izračuna prva nit z lokalnim indeksom `threadIdx.x = 0`, ki zaporedno sešteje vse kvadrate razlik, ki so jih niti prej shranile v skupni pomnilnik
  - gostitelj
    - z naprave kopiramo vektor delnih vsot, ki ima toliko elementov, kot je blokov niti
    - zaporedno seštejemo delne vsote in izračunamo koren vsote

<img src="slike/razdalja-skupni-pomnilnik.png" width="80%" />

- [razdalja-ld1.cu](koda/razdalja/razdalja-ld1.cu)
  - skupni pomnilnik rezerviramo dinamično: `extern __shared__ float part[];`, velikost v bajtih podamo kot tretji argument v trojnih trikotnih oklepajih
  - pri seštevanju uporabimo register

- [razdalja-ld2.cu](koda/razdalja/razdalja-ld2.cu)
  - zaporedno seštevanje delne vsote kvadratov zamenjamo s seštevanjem po drevesu, korak povečujemo
  - po vsakem koraku potrebujemo pregrado

  <img src="slike/razdalja-drevo-korak-raste.png" width="60%" />

- [razdalja-ld3.cu](koda/razdalja/razdalja-ld3.cu)
  - seštevanje po drevesu, korak zmanjšujemo

  <img src="slike/razdalja-drevo-korak-pada.png" width="60%" />

- [razdalja-la1.cu](koda/razdalja/razdalja-la1.cu)
  - prenos vektorja delnih vsot zamenjamo z atomarnim seštevanjem (`atomicAdd`)

- [razdalja-la2.cu](koda/razdalja/razdalja-la2.cu)
  - pretirana uporaba atomarnega seštevanja
  - pri dolgih vektorjih je rezultat netočen, saj velikemu številu v enojni natančnosti prištevamo zelo majhna števila

## Primer: bitonično urejanje

- bitonično urejanje je izpeljanka urejanja z zlivanjem, pri kateri so pari elementov, ki jih primerjamo, znani vnaprej in niso odvisni od vrednosti
- bitonična rezina je zaporedje elementov, v katerem vrednosti najprej naraščajo, potem pa padajo, ali obratno
- če je rezina bitonična, jo znamo urediti z razpolavljanjem
  - primerjamo elemente, oddaljene za pol rezine, in manjšega postavimo v zgornjo polovico (pri padajočem urejanju v spodnjo)
    - vsi elementi v zgornji polovici so potem manjši ali enaki elementom v spodnji polovici (pri padajočem urejanju obratno)
    - obe polovici sta spet bitonični, zato postopek ponovimo na vsaki posebej, dokler ne pridemo do sosednjih elementov
  - primer: urejanje bitonične rezine z osmimi elementi na spodnji sliki
- kako pridemo do bitonične rezine?
  - sosednji rezini uredimo v nasprotnih smereh, prvo naraščajoče in drugo padajoče; skupaj tvorita dvakrat daljšo bitonično rezino
  - začnemo s pari elementov in velikost rezine podvajamo
- algoritem je enostavno vzporediti: v vsakem koraku niti delajo na ločenih parih, pred naslednjim korakom pa niti sinhroniziramo s pregrado
- primerjave elementov v vsakem koraku sledijo vzorcu metulja (podobno kot pri algoritmu FFT)
- pri osnovnem algoritmu mora biti število elementov v tabeli potenca števila 2

- primer: urejanje 8 števil: 2, 5, 7, 13, 3, 11, 17, 19
  - imamo $\log_2{8}=3$ primerjave z velikostmi rezin $k=2, 4, 8$
    - ob primerjavi elementa po potrebi zamenjamo glede na zahtevano urejanje (naraščajoče, padajoče)
    - vsaka primerjava je sestavljena iz $\log_2{k}$ korakov, kjer primerjamo elemente, oddaljene za $j=k/2, k/4, \ldots, 1$
  - prva primerjava poteka na rezinah velikosti $k=2$
    - primerjamo sosednje elemente, ki jih izmenično urejamo naraščajoče in padajoče
    - po dve sosednji rezini skupaj tvorita bitonično rezino velikosti 4
  - druga primerjava poteka na rezinah velikosti $k=4$ v dveh korakih
    - najprej med elementi, ki so oddaljeni za $j=2$, s čimer v zgornji rezini urejamo naraščajoče, v spodnji rezini pa padajoče
    - nato še med elementi, ki so oddaljeni za $j=1$, saj moramo ponovno urediti elemente znotraj obeh rezin – v zgornji rezini urejamo naraščajoče, v spodnji rezini pa padajoče
    - rezultat primerjave sta dve rezini, prva urejena naraščajoče, druga padajoče; skupaj tvorita bitonično rezino velikosti 8
  - tretja primerjava poteka na eni sami rezini velikosti $k=8$, ki jo urejamo naraščajoče v treh korakih
    - najprej primerjamo elemente, ki so oddaljeni za $j=4$
    - nato postopek ponavljamo na pol manjši razdalji, $j=j/2$
    - zaključimo, ko naredimo primerjave za $j=1$

- shema urejanja 8 elementov iz primera

<img src="slike/bitonicno-urejanje.png" width="100%" />

- zaporedna koda za bitonično urejanje vektorja $\mathbf{a}$

  ```C
  for (int k = 2; k <= tableLength; k <<= 1) 
      for (int j = k/2; j > 0; j >>= 1)
          for (int i1 = 0; i1 < tableLength; i1++) {  // element 1
              int i2 = i1 ^ j;                        // element 2
              int dec = i1 & k;                       // padajoče ali naraščajoče
              if (i2 > i1)                            // primerjamo samo enkrat
                  if ((dec == 0 && a[i1] > a[i2]) || (dec != 0 && a[i1] < a[i2])) {
                      int temp = a[i1];
                      a[i1] = a[i2];
                      a[i2] = temp;
                  }
          }
  ```

- [urejanje-o.cu](koda/urejanje/urejanje-o.cu)
  - gostitelj
    - izvaja zanki po indeksih `k` in `j`
    - globalna sinhronizacija ob novem klicu ščepca
  - naprava
    - vzporedimo najbolj notranjo zanko (indeks `i1`)
    - indeks prvega elementa `i1` določimo iz globalnega indeksa niti `gid`
  - dela samo polovica niti (pogoj `i2 > i1`)

- [urejanje-ov.cu](koda/urejanje/urejanje-ov.cu)
  - zaposlimo vse niti
  - število elementov je dvakrat tolikšno, kot je število niti – spremembe v ščepcu in na gostitelju
  - bolj zoprn izračun prvega elementa, ki ga ureja izbrana nit, `i1 = 2*j * (int)(gid/j) + (gid%j);`

- [urejanje-n.cu](koda/urejanje/urejanje-n.cu)
  - dokler urejamo rezine, ki so manjše ali enake dvakratniku števila niti v bloku, lahko delamo sinhronizacijo v bloku
  - ščepec `bitonicSort` spremenimo v funkcijo, ki se izvaja samo na napravi (`__device__`)
  - naredimo tri ščepce, ki kličejo funkcijo `bitonicSort`
    - `bitonicSortStart`
      - se zažene prvi in ureja, dokler $k$ ne preseže dvakratnika števila niti v bloku
      - vključuje zanki po indeksih `k` in `j` in sinhronizacijo v bloku s `__syncthreads()`
    - `bitonicSortMiddle`
      - zunanji zanki izvaja gostitelj, tako kot prej pri ščepcu `bitonicSort`
    - `bitonicSortFinish`
      - prevzame zaključno urejanje rezine, ko je razdalja med elementi $j$ enaka ali manjša od števila niti v bloku

- [urejanje-nl.cu](koda/urejanje/urejanje-nl.cu)
  - ščepca `bitonicSortStart` in `bitonicSortFinish` podatke najprej skopirata iz globalnega v skupni pomnilnik, jih uredita in po urejanju zapišeta nazaj v globalni pomnilnik
  - podatke v ščepcu `bitonicSortMiddle` preberemo in po potrebi preuredimo samo enkrat, zato bo uporaba skupnega pomnilnika kvečjemu upočasnila izvajanje
