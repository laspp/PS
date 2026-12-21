# Protokoli za razširjanje sporočil [UDS:11.1, CDS:4.2, 4.3]

- pošiljatelj sporočilo pošilja vsem procesom v skupini, tudi sebi
- skupina je lahko statična ali dinamična
- pomemben element v kompleksnejših porazdeljenih algoritmih

## Modeli dostave sporočil

### Dostava po najboljših močeh

- pošiljatelj poskusi poslati sporočilo vsem procesom, izgubljenega sporočila ne pošlje ponovno
- ne zagotavlja, da sporočilo dobijo vsi delujoči procesi
- primer: razširjanje sporočil na ravni omrežne opreme (IP multicast)

  <img src="slike/razsirjanje-po-najboljsih-moceh.png" width="50%" />

### Zanesljiva dostava sporočil

- zagotavlja, da sporočilo sčasoma dobijo vsi delujoči procesi
- preprosta rešitev
  - proces pošilja sporočilo vsakemu procesu v skupini posebej
  - če se sporočilo izgubi, ga proces pošlje ponovno
  - če se pošiljatelj med pošiljanjem zruši, sporočila nekateri procesi ne dobijo nikoli
- za zanesljivo dostavo morajo prejemniki sodelovati pri razširjanju sporočila

  <img src="slike/nedostavljeno-sporocilo.png" width="35%" />

#### Nestrpno razširjanje (*angl.* eager)

- ko proces prvič prejme sporočilo, ga prepošlje vsem ostalim procesom
- zelo neučinkovito: $n$ procesov, vsak prejme $n-1$ enakih sporočil, zahtevnost $O(n^2)$

  <img src="slike/razsirjanje-nestrpno.png" width="50%" />

#### Razširjanje z govoricami (*angl.* gossip)

- skupina epidemičnih protokolov
- ko proces prvič prejme sporočilo, ga prepošlje podanemu številu naključno izbranih procesov; čim večja je skupina, tem več procesov mora izbrati (sorazmerno z $\log n$)
- protokoli ne zagotavljajo popolnoma zanesljive dostave
- verjetnost, da sporočilo ne bo dostavljeno vsem procesom, je majhna
- zahtevnost $O(n\log n)$, bistveno bolj učinkovito od nestrpne različice

  <img src="slike/razsirjanje-govorice.png" width="70%" />

## Vrstni red dostave

- različne zahteve glede vrstnega reda dostave sporočil
- ogrodje za razširjanje sporočil
  - aplikacija na procesu pošiljatelju pokliče upravljalnik sporočil
  - upravljalnik sporočil pošlje sporočila ostalim procesom (prejemnikom), vsakemu posebej
  - ko prejemnik prejme sporočilo, ga upravljalnik sporočil posreduje aplikaciji prejemnika
  - odvisno od zahtev algoritma glede vrstnega reda dostave sporočil, lahko med prejemom sporočila in posredovanjem aplikaciji nastane večja zakasnitev

  <img src="slike/dostava-sporocil.png" width="70%" />

### Modeli

#### Razširjanje FIFO

- *angl.* first-in-first-out
- najosnovnejši protokol
- sporočila, ki jih pošilja posamezen proces, morajo biti vsem procesom dostavljena v enakem vrstnem redu, kot so bila poslana
- vrstni red sporočil, ki jih pošiljajo različni procesi, je poljuben
- primer
  - veljavni vrstni red: ($m_1$, $m_2$, $m_3$), ($m_1$, $m_3$, $m_2$) ali ($m_2$, $m_1$, $m_3$)
  - vzročnost na sliki ne velja, saj proces $C$ prejme $m_2$ prej kot $m_1$

  <img src="slike/razsirjanje-fifo.png" width="45%"/>

#### Vzročno razširjanje

- *angl.* causal broadcast
- dopolnjeno razširjanje FIFO
  - če se je pošiljanje sporočila $m_1$ zgodilo pred pošiljanjem sporočila $m_2$, mora biti sporočilo $m_1$ vsem procesom dostavljeno pred sporočilom $m_2$
  - če sta sporočili poslani sočasno, vrstni red dostave ni pomemben
- na zgornji sliki: proces $C$ bo moral zadržati sporočilo $m_2$, dokler ne prejme sporočila $m_1$
- primer vzročnega razširjanja
  - procesa $A$ in $B$ oddajata sočasno sporočili $m_3$ in $m_2$, zato sta vrstna reda dostave ($m_1$, $m_2$, $m_3$) in ($m_1$, $m_3$, $m_2$) oba pravilna

  <img src="slike/razsirjanje-vzrocno.png" width="45%"/>

#### Popolnoma urejeno razširjanje

- *angl.* total order broadcast
- zahteva, da so sporočila vsem procesom dostavljena v enakem vrstnem redu
- vrstni red dostave sporočil ni predpisan in ni nujno enak vrstnemu redu pošiljanja
- primer popolnoma urejenega razširjanja

  <img src="slike/razsirjanje-urejeno.png" width="100%"/>

#### Popolnoma urejeno razširjanje FIFO

- zlitje popolnoma urejenega razširjanja in razširjanja FIFO
- sporočila morajo biti vsem procesom dostavljena v enakem vrstnem redu (popolnoma urejeno razširjanje)
- sporočila, poslana iz posameznega procesa, morajo biti vsem procesom dostavljena v istem vrstnem redu, kot so bila poslana (razširjanje FIFO)

### Hierarhija modelov razširjanja

<img src="slike/razsirjanje-hierarhija.png" width="50%" />

### Algoritmi

#### Algoritem za razširjanje FIFO

- psevdokoda

  ```go
  // inicializacija procesa
  sent = 0
  delivered = [0, 0, ..., 0]
  buffer = []
  // proces i pošilja sporočilo m
  if send {
    msg = {i, sent, m}
    channel <- msg
    sent++
  }
  // proces i prejme sporočilo
  if recv {
    msg = <- channel        // msg = {j, sent_j, m_j}
    buffer = append(buffer, msg)
    for exists {k, delivered[k], m} in buffer {
      application <- m
      buffer = remove(buffer, {k, delivered[k], m})
      delivered[k]++
    }
  }
  ```

  - lokalne strukture
    - `sent` je število sporočil, ki jih je poslal proces `i`
    - `delivered[j]` hrani število sporočil procesa `j`, ki jih je proces `i` že posredoval aplikaciji
    - `buffer` hrani sporočila, dokler jih algoritem ne posreduje aplikaciji
  - pošiljanje
    - vsako sporočilo `{i, sent, m}` je označeno z oznako pošiljatelja (`i`), zaporedno številko poslanega sporočila (`sent`) in vsebino (`m`)
  - prejem
    - sporočilo damo v tabelo `buffer`
    - v tabeli pogledamo, ali ima sporočilo od katerega koli pošiljatelja (`k`) pričakovano zaporedno številko `delivered[k]`
    - če obstaja, sporočilo posredujemo aplikaciji, ga izbrišemo iz tabele in povečamo pričakovano zaporedno številko naslednjega sporočila
    - postopek ponavljamo, dokler taka sporočila obstajajo

#### Algoritem za vzročno razširjanje

- algoritem podoben algoritmu FIFO
- namesto štetja prejetih sporočil vpeljemo sistem, podoben vektorski uri (vektorska ura šteje vse dogodke, tu štejemo samo sporočila, posredovana aplikaciji)
- psevdokoda

  ```go
  // inicializacija procesa
  sent = 0
  delivered = [0, 0, ..., 0]
  buffer = []
  // proces i pošilja sporočilo m
  if send {
    counters = delivered  // kopija
    counters[i] = sent
    msg = {i, counters, m}
    channel <- msg
    sent++
  }
  // proces i prejme sporočilo
  if recv {
    msg = <- channel    // msg = {j, counters_j, m_j}
    buffer = append(buffer, msg)
    for exists {k, c, m} in buffer && c <= delivered {
      application <- m
      buffer = remove(buffer, {k, c, m})
      delivered[k]++
    }
  }
  ```

  - v sporočilu ne pošiljamo zaporedne številke, ampak vektor vseh števcev (`counters`)
    - vektor števcev najprej nastavimo na `delivered`, ki šteje, koliko sporočil drugih procesov smo že posredovali aplikaciji; s tem poskrbimo, da bodo drugi procesi ta sporočila posredovali aplikaciji pred zdaj oddajanim sporočilom
    - lasten števec nastavimo na število oddanih sporočil; s tem zagotovimo, da bomo ohranjali vrstni red (FIFO) med sporočili, ki jih pošilja izbrani proces
  - sporočilo posredujemo aplikaciji samo v primeru, ko velja `c <= delivered` – vsak števec v `c` je manjši ali enak istoležnemu števcu v `delivered`; primerjava je resnična samo v primeru, ko so bila aplikaciji že posredovana vsa predhodna sporočila
  - posodobimo števec pošiljatelja sporočila, ki smo ga posredovali aplikaciji

#### Popolnoma urejeno razširjanje in popolnoma urejeno razširjanje FIFO

- pristop z voditeljem
  - sporočilo, ki ga proces želi razširiti med ostale, pošlje voditelju
  - uporabimo algoritem razširjanja FIFO
