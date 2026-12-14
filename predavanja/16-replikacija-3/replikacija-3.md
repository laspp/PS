# Replikacija

## Soglasje [UDS:10.2]

- *angl.* consensus
- o soglasju govorimo, ko
  - skupina procesov sodeluje, da doseže isti cilj
  - skupina procesov soglaša o vrednosti ali stanju kljub napakam v sistemu
  - vrednost ali stanje je predlagal eden od procesov
- replikacija z algoritmom raft rešuje problem soglasja
  - potrjeni del dnevnika je zaporedje zapisov, o katerih so procesi soglašali
- praktični primeri uporabe soglasja
  - replikacija s končnimi avtomati
  - veriženje blokov
  - porazdeljene podatkovne baze
  - [Apache ZooKeeper](https://zookeeper.apache.org/)
    - uporablja protokol Zab (*angl.* ZooKeeper atomic broadcast), soroden algoritmu Paxos
    - visoko zanesljiv strežnik za koordinacijo v porazdeljenih sistemih
    - hierarhična shramba ključ-vrednost z brisanjem ključa ob poteku časovno omejenega zakupa
    - izbiranje voditelja z zakupom ključa
      - procesi poskusijo ustvariti isti časovno omejeni ključ; uspe samo enemu, ki postane voditelj
      - voditelj zakup podaljšuje s periodičnimi sporočili; ko ga preneha podaljševati, se ključ izbriše in procesi ponovijo volitve
    - strežnik ZooKeeper ima vgrajen robusten algoritem soglasja in ga ponuja prek programskega vmesnika
    - porazdeljena aplikacija lahko strežnik ZooKeeper uporablja kot storitev soglasja
      - proces strežniku pošlje ključ, novo vrednost in številko različice ključa, ki jo je prebral
      - če se številka različice ujema, strežnik zapiše novo vrednost, sicer zahtevo zavrne
      - podobno kot atomarna operacija CAS (*angl.* compare and swap) v sistemih s skupnim pomnilnikom

## Modeli skladnosti [UDS:10.3]

- želimo si, da shramba učinkovito streže odjemalcem in da so podatki skladni
- algoritem raft
  - shramba, odporna na napake
  - vpis v shrambo se ne zgodi v trenutku
    - odjemalec zahtevo posreduje preko voditelja
    - voditelj zahtevo razširi med sledilce
    - ko dobi večinsko potrditev, obvesti odjemalca o uspešnem vpisu
    - vemo, da se je vpis zgodil nekje med oddajo zahteve in sprejemom potrditve
    - v sistemu s skupnim pomnilnikom z branjem, ki sledi vpisu, preberemo novo vrednost; v sistemih s porazdeljenim pomnilnikom na to ne smemo računati
  - tudi branje se ne zgodi v trenutku
    - pred vsakim branjem mora proces preveriti, ali je še voditelj; šele nato lahko odgovori odjemalcu
    - voditelj predstavlja ozko grlo
  - pri branju ne spreminjamo stanja shrambe, zato bi lahko bralne zahteve stregli tudi drugi procesi v skupini
    - s porazdeljevanjem branja dobimo bolj odziven sistem
    - replikacija se ne zgodi hipoma, procesi imajo lahko v danem trenutku različne slike shrambe
      - voditelj najhitreje posodobi shrambo
      - dva sledilca imata lahko različno sodobni shrambi

        <img src="slike/skladnost-vpis.png" width="60%" />

- model skladnosti je dogovor med strežniki (shrambo) in odjemalci: določa, katere vrednosti lahko shramba vrne pri branju

### Stroga skladnost

- pisanja in branja potekajo izključno preko voditelja
- za odjemalce je videti, kot da je shramba brez kopij; atomarne operacije na ravni skupine, ki izvaja replikacijo
- zavedati se moramo, da pisanja in branja trajajo nekaj časa

  <img src="slike/skladnost-stroga.png" width="45%" />

### Zaporedna skladnost

- za večjo odzivnost sistema moramo tudi sledilcem dovoliti, da strežejo bralne zahteve
- sledilci zaostajajo za voditeljem, eni bolj kot drugi
- osveževanje shrambe poteka pri vseh zaporedno, v enakem vrstnem redu
- to lahko dosežemo, če odjemalci vedno komunicirajo z istim procesom (voditeljem ali sledilcem)
- če dva odjemalca pri branju komunicirata vsak s svojim procesom, bosta videla enako zaporedje vrednosti, vendar bosta isto spremembo najverjetneje opazila ob drugem času

  <img src="slike/skladnost-zaporedna.png" width="60%" />

- primer: proizvajalec in porabnik: porabnik pobira izdelke s police v enakem vrstnem redu, kot jih nanjo odlaga proizvajalec; porabnik ves čas zaostaja za proizvajalcem

### Končna skladnost

- dovolimo, da odjemalec komunicira s katerim koli procesom v skupini, ki izvaja replikacijo z voditeljem
  - imamo dva sledilca, pri vpisovanju številke 7 sledilec 1 zaostaja za sledilcem 2
  - odjemalec 2 najprej bere preko sledilca 2, ko ta postane nedosegljiv, začne brati preko sledilca 1; ob prvem branju iz sledilca 1 bo lahko videl starejšo vrednost (5), kot jo je že prebral (7)
- če se vpisovanja v shrambo zaključijo, bo sčasoma (na koncu) shramba na vseh sledilcih enaka kot na voditelju

  <img src="slike/skladnost-koncna.png" width="60%" />

- pisanje pravilno delujočih aplikacij nad tako shrambo je zahtevno, ker morajo predvideti zastarele vrednosti
- pri mnogih aplikacijah ni tako pomembno, da so vrednosti res do konca posodobljene (štetje dostopov do spletne strani)

### Teorem CAP

- lahko se zgodi, da zaradi težav v omrežju odjemalci ne morejo več komunicirati z voditeljem; sistem lahko
  - zavrača zahteve (stroga skladnost)
  - ostane dostopen, tako da odjemalci komunicirajo z dostopnimi sledilci (končna skladnost)
- teorem o skladnosti, dostopnosti in odpornosti na razdelitev omrežja (*angl.* consistency, availability, (network) partition tolerance)
  - teorem predpostavlja strogo skladnost
  - zagotovimo lahko dve od treh lastnosti
  - če ne bi bilo težav z omrežjem, bi lahko zagotovili skladnost in dostopnost
  - bolj realno je, da pride do težav v omrežju; v tem primeru lahko izbiramo med skladnostjo in dostopnostjo
  - teorem CAP predvideva, da je sistem dostopen, če prej ali slej odjemalec dobi odziv; če se sistem odziva počasi, je bolj ali manj neuporaben; za mnoge realne sisteme je ta zahteva prešibka
- znotraj podatkovnega centra so težave na omrežju redke
  - teorem PACELC (*angl.* network partitioning, availability, consistency, else latency, consistency) je razširitev teorema CAP
  - prvi del (PAC) pokriva razdelitev omrežja, drugi del (ELC) pa trdi, da ob nerazdeljenem omrežju izbiramo med skladnostjo in latenco
  - čim večje so potrebe po skladnosti, tem več je usklajevanja med procesi, zato so odzivni časi daljši
- nekatere podatkovne baze, na primer Azure Cosmos DB in Cassandra, imajo možnost izbiranja med skladnostjo in latenco
- vedno gre za tehtanje med stopnjo skladnosti (zahteva koordinacijo med procesi) in učinkovitostjo delovanja
- za zagotavljanje večje odzivnosti je smiselno imeti dve ravnini: nadzorno (soglasje) in podatkovno za streženje odjemalcem, kot pri verižni replikaciji

## Replikacija brez sporov [UDS:11.2]

- za replikacijo potrebujemo
  - popolnoma urejeno razširjanje podatkov, ki zagotavlja, da vsak proces (replika), kljub napakam v sistemu, dobi zapise v enakem vrstnem redu
  - deterministično funkcijo, ki glede na zahteve posodobi shrambo
- ozko grlo je pošiljanje pisalnih zahtev preko ene replike
  - če ne zahtevamo popolne urejenosti razširjanih zapisov, bi zahteve za pisanje lahko sprejemal vsak proces
- razlike med replikami so lahko začasne
- kako zagotoviti, da ne prihaja do stalnih razlik med replikami?

  <img src="slike/replikacija-hkratno-pisanje.png" width="60%" />

- cilj razširjanja sporočil je stroga končna skladnost
  - končna dostava: vsaka posodobitev sčasoma pride do vseh replik
  - stroga konvergenca:
    - repliki, ki sta dobili enake posodobitve, imata enako stanje
    - velja, če vrstni red posodobitev ni pomemben
- vsaka replika
  - na bralno zahtevo odgovori s stanjem lokalne shrambe
  - na pisalno zahtevo posodobi lokalno shrambo in posodobitev razširi med ostale replike
  - ob sporočilu druge replike prejeto posodobitev združi s svojim stanjem

- rešitev je primerna za monotone aplikacije
  - shrambo dopolnjujemo z novimi zapisi
  - brisanje izvedemo kot dodajanje oznake za izbris; zapis ostane v shrambi, a ga ne vidimo več
  - podatkovni tipi CRDT za replikacijo brez sporov (*angl.* conflict-free replicated data types)
    - števci, slovarji, množice, grafi, posebni registri
  - primer nemonotone in monotone operacije

    <img src="slike/operacija-nemonotona-monotona.png" width="100%" />

  - posebni registri
    - register LWW (*angl.* last-writer-wins): ohrani se zapis z novejšim časovnim žigom; fizična ura na sliki, Lamportova ura v kombinaciji z oznako procesa je boljša izbira
    - večvrednostni register (*angl.* multi-value register): ohrani vse sočasne vrednosti (sočasnost zazna z vektorskimi urami)

      <img src="slike/registri-monotoni.png" width="100%" />

### Primeri uporabe

- shramba ključ-vrednost [Amazon DynamoDB](https://docs.aws.amazon.com/amazondynamodb/latest/developerguide/Introduction.html), pisanja v globalne tabele sprejme replika v vsaki regiji, sočasna pisanja istega elementa razrešuje z registri LWW
- podatkovna baza NoSQL [Apache Cassandra](https://cassandra.apache.org/)
