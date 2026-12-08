# Replikacija

## Replikacija z voditeljem (algoritem raft) [UDS:9, 10.1]

- dva znana protokola: Paxos in Raft
  - podobne lastnosti – odpornost na napake in zmogljivost
  - [Paxos](https://en.wikipedia.org/wiki/Paxos_(computer_science))
    - Leslie Lamport, 1998
    - zelo kompleksen, teoretičen in zelo splošen
    - prevelik razkorak med opisom in potrebami realnega sistema; ker ni dovolj natančno opisan za dobro izvedbo, programerji dodajajo svoje (nepreverjene) rešitve
    - izpeljanke brez stalnega voditelja (EPaxos) so bolj odzivne v primeru, ko so procesi porazdeljeni po vsem svetu
  - [Raft](https://raft.github.io/)
    - Ongaro, Ousterhout, 2014
    - zasnovan zato, da je razumljiv
    - algoritem ima manj stanj in enostavnejše mehanizme za obvladovanje sistema
    - veliko večino časa se sistem obnaša predvidljivo, v primeru težav (izpad procesa in podobno) mogoče traja malo dlje, da se znova vzpostavi
- tipične napake: odpoved procesa, izguba, podvajanje, zakasnitev in zamenjan vrstni red sporočil, razdelitev omrežja
- algoritem ne obvladuje bizantinskih napak
- algoritem predpostavlja obnovljive procese, sprejemljive izgube sporočil in delno sinhrono obnašanje
- potrebujemo voditelja, ki določa vrstni red zahtev in jih razširja ostalim procesom
- procesi se morajo uskladiti – morajo soglašati (*angl.* consensus) glede
  - izbire voditelja in
  - replikacije podatkov
- dva končna avtomata
  - vsak proces je končni avtomat: lahko je v enem od treh stanj: sledilec, kandidat, voditelj
  - shramba je deterministični končni avtomat: vhodi so operacije nad shrambo, shramba spremeni svoje stanje, ob zahtevi odjemalca nastavi ustrezen izhod
  - algoritem raft skrbi za dnevnik zapisov
    - zapisi so operacije, s katerimi posodabljamo shrambo
    - ko procesi soglašajo o dnevniških zapisih, je osveževanje shrambe enostavno
    - če na vsaki shrambi operacije izvedemo v enakem vrstnem redu, bo končno stanje vseh shramb enako

      <img src="slike/raft-arhitektura.png" width="75%" />

- glavni elementi algoritma raft
  - izbiranje voditelja
    - volitve, izguba voditelja, volitve, izguba voditelja, ...
  - replikacija dnevnika
    - problem usklajevanja dnevnikov sledilcev z dnevnikom voditelja
  - zagotavljanje odpornosti
    - voditelj je lahko samo proces z dovolj sodobnim dnevnikom

### Izbiranje voditelja

- čas v algoritmu raft se meri v poljubno dolgih volilnih obdobjih (*angl.* terms)
  - obdobja so oštevilčena, vrednosti monotono naraščajo
  - vsako obdobje se začne z izbiranjem voditelja (volitvami), nato sledi replikacija dnevnika
  - za zmago na volitvah se lahko poteguje več kandidatov
  - če volitve niso uspešne (noben od kandidatov ne dobi dovolj glasov), jih ponovimo

    <img src="slike/raft-obdobja.png" width="75%" />

- voditelj ostaja glavni, dokler ne odstopi ali postane nedostopen; takrat ostali procesi, sledilci, izberejo novega
- algoritem mora zagotavljati, da je v vsakem obdobju izvoljen največ en voditelj, ki lahko dopolnjuje dnevnik
- dokler v sistemu ni voditelja, je sistem nedostopen; lahko si zapomni zahteve odjemalcev ali pa jih zavrne

#### Proces kot končni avtomat

- vsak proces je končni avtomat v enem od treh stanj:
  - sledilec, ki priznava nekoga drugega za voditelja
  - kandidat, ki volitve začne in sebe predlaga za voditelja
  - voditelj, ki sledilcem pošilja sporočila za dopolnitev dnevnika

- dva tipa sporočil
  - kandidat pošilja zahtevo za glasovanje (`RequestVote`)
  - voditelj pošilja zahteve za dopolnjevanje dnevnika (`AppendEntries`)

#### Prehajanje med stanji

- ob zagonu so vsi procesi v stanju sledilec
- sledilec
  - pričakuje, da ga voditelj redno obvešča s sporočili za dopolnitev dnevnika ali s srčnim utripom
  - ob vsakem sporočilu z višjo številko obdobja sledilec privzame to obdobje
  - dovoljen čas čakanja na sporočilo se nastavi na naključno vrednost (150–300 ms) vsakič, ko sledilec dobi sporočilo trenutnega voditelja ali ko odda glas
  - če preteče dovoljen čas čakanja na sporočilo, sledilec sklepa, da voditelja ni več in postane kandidat
- kandidat
  - začne novo obdobje, ki je označeno z za ena višjo zaporedno številko
    - sebe predlaga za voditelja in glasuje zase
    - ostalim procesom pošlje sporočilo naj glasujejo zanj (`RequestVote`)
  - zahteva za glasovanje (`RequestVote`) vključuje številko obdobja, oznako kandidata ter številko in obdobje njegovega zadnjega zapisa; po njih proces presodi, ali je kandidatov dnevnik dovolj sodoben
  - proces ostane kandidat, dokler sam ali nekdo drug ne zmaga na volitvah
    - kandidat zmaga na volitvah
      - če zanj glasuje večina vseh procesov v skupini (tudi nedostopni štejejo)
      - vsak proces lahko v enem volilnem obdobju glasuje samo enkrat
        - zato proces obdobje, svoj glas in dnevnik zapiše na disk, preden odgovori na sporočilo; sicer bi lahko po ponovnem zagonu v istem obdobju glasoval dvakrat
      - večinsko pravilo zagotavlja, da bo največ en kandidat zmagal na volitvah
    - kandidat izgubi volitve
      - če od drugega procesa (novega voditelja) dobi srčni utrip z enako ali višjo oznako obdobja
      - sprejme novega voditelja in se vrne v stanje sledilca
    - nimamo zmagovalca
      - več sledilcev se je hkrati spremenilo v kandidate in nihče ni dobil večine glasov
      - po preteku dovoljenega časa čakanja na izid volitev kandidat začne novo volilno obdobje
  - ob sprejemu sporočila z višjo številko obdobja kandidat privzame to obdobje in postane sledilec
- voditelj
  - o svoji vlogi periodično obvešča ostale procese
    - pošiljanje sporočil z zahtevo za dopolnitev dnevnika (`AppendEntries`)
    - če zahtev ni, po preteku določenega časa pošlje srčni utrip (prazna zahteva za dopolnitev)
  - zahteva za dopolnitev (`AppendEntries`) vključuje
    - številko obdobja in oznako voditelja; po oznaki sledilci zahteve odjemalcev preusmerijo na voditelja
    - številko in obdobje zapisa pred novimi zapisi (`prevLogIndex`, `prevLogTerm`); z njima sledilec preveri, ali se njegov dnevnik ujema z voditeljevim
    - nove zapise (srčni utrip jih nima)
    - številko zadnjega potrjenega zapisa (`leaderCommit`); po njej sledilci vedo, katere zapise lahko izvedejo na shrambi
  - ob sprejemu sporočila z višjo številko obdobja voditelj privzame to obdobje in postane sledilec


<img src="slike/raft-avtomat.png" width="60%" />

#### Ilustracija delovanja z orodjem Raftscope

- program [Raftscope](https://raft.github.io)
  - pet procesov
  - proces kandidat ima v notranjosti kroge, ki označujejo, kdo je glasoval zanj
  - obrobljen proces je voditelj
- primer 1: izbiranje voditelja
  - na začetku vsi sledilci
  - eden postane kandidat (nepopolna debela siva obroba označuje dovoljen čas za izvedbo volitev)
  - kandidat pošlje sporočilo `RequestVote` (zelene barve)
  - sledilci prevzamejo obdobje
  - sledilci glasujejo zanj (potrditev zelene barve, polne pike v kandidatu označujejo, kdo je glasoval zanj)
  - ko je izglasovan, postane voditelj (debel črn rob)
  - pošilja srčni utrip – sporočilo `AppendEntries` brez zapisov (oranžne barve)
- primer 2: dva kandidata
  - ponovno zaženemo aplikacijo (desni klik, Reload Page)
  - zaustavimo simulacijo (tipka .)
  - povečamo verjetnost, da bomo imeli dva kandidata hkrati (tipka A)
  - nadaljujemo simulacijo (tipka .)
  - eden zmaga
- primer 3: dva kandidata hkrati, volitve brez zmagovalca
  - ponovno zaženemo aplikacijo (desni klik, Reload Page)
  - zaustavimo simulacijo (tipka .)
  - en proces ustavimo (desni klik nanj in stop)
  - povečamo verjetnost, da bomo imeli dva kandidata hkrati (tipka A)
  - nadaljujemo simulacijo (tipka .)
  - lahko prvi dobi tri glasove, drugi enega ali pa oba dobita po dva glasova
  - če dobi vsak dva glasova
    - kandidata še naprej pošiljata zahtevo za glasovanje nedostopnemu procesu, a odgovora ne dobita
    - lahko bi se oba kandidata pomenila, kdo bo postal voditelj, ampak algoritem raft v svoji enostavnosti tega ne podpira
    - sistem čaka, da se izteče eden od dovoljenih časov
      - volitve za kandidata trajajo predolgo
      - sledilec predolgo ne dobi sporočila od voditelja
    - začne novo obdobje
- primer 4: potem, ko imamo voditelja, enemu od sledilcev poteče časovnik
  - ustavimo simulacijo (tipka .)
  - na enem od sledilcev se izteče časovnik (desni klik nanj in timeout)
  - nadaljujemo simulacijo (tipka .)
  - sledilec postane kandidat z višjo oznako volilnega obdobja, zmaga na volitvah
- primer 5: imamo voditelja, sporočila ne pridejo do sledilca, sledilec sproži nove volitve
  - počakamo, da sporočila letijo proti sledilcem
  - ustavimo simulacijo (tipka .)
  - sporočilo, ki gre proti izbranemu sledilcu, uničimo (desni klik na sporočilo in drop)
  - nadaljujemo simulacijo (tipka .)
  - postopek ponavljamo, dokler izbranemu sledilcu ne poteče časovnik
  - sledilec sproži nove volitve

### Replikacija dnevnika

- vsak proces v sistemu ima svojo shrambo
- voditelj je edini proces, ki lahko zahteva spreminjanje shrambe
- zahteve za spremembo shrambe zapisuje v svoj lokalni dnevnik
  - dnevnik je urejen seznam zapisov
  - vsak zapis vključuje
    - deterministično operacijo nad shrambo (za replikacijo shrambe)
    - številko obdobja, v katerem je voditelj zapis ustvaril
  - številka zapisa določa položaj zapisa v dnevniku
- lokalni dnevnik razširja na sledilce
- voditelj pošilja sporočila vsakemu sledilcu posebej
- vsak sledilec gradi svoj dnevnik iz prejetih sporočil
- proces lahko zapise, ki jih je voditelj potrdil (zapisani so na večini procesov), uporabi za posodobitev shrambe
  - operacije v zapisih izvaja po vrsti, od starejše proti novejši
  - ker je shramba končni avtomat, bo prej ali slej njeno stanje enako stanju voditeljeve shrambe

    <img src="slike/raft-dnevnik.png" width="75%" />

### Algoritem

- odjemalec pošlje voditelju zahtevo za operacijo nad shrambo
- voditelj operacijo doda na konec svojega dnevnika kot nov zapis s številko trenutnega obdobja
- voditelj nato zapis razširi (pošlje) sledilcem
  - voditelj lahko v enem sporočilu pošlje več zapisov, potrjevanje zapisov pa gre po vrstnem redu
  - če po preteku določenega časa ni novih operacij, voditelj pošlje sporočilo `AppendEntries` brez zapisov (srčni utrip)
- sledilec zapis doda v svoj dnevnik in voditelju potrdi sprejem
- ko voditelj prejme dovolj potrditev (večina), privzame, da je zapis potrjen in operacijo iz zapisa izvede na svoji shrambi
- voditelj pošlje potrditev odjemalcem
- voditelj sledilcem sporoči, do kod so zapisi potrjeni, s poljem `leaderCommit` v naslednjem sporočilu ali srčnem utripu
- sledilec ob prejemu sporočila potrdi svoj zapis in izvede operacijo na svoji shrambi
- nov voditelj ne ve, kateri zapisi iz prejšnjih obdobij so že potrjeni; zapisa iz prejšnjega obdobja ne sme šteti za potrjenega samo zato, ker je na večini procesov
  - ob zmagi na volitvah zato v dnevnik doda zapis z operacijo nop (*angl.* no operation) s številko svojega obdobja
  - ko je zapis nop na večini procesov, je potrjen, z njim pa tudi vsi zapisi pred njim
  - šele nato voditelj zanesljivo ve, kateri zapisi so potrjeni, in lahko odgovarja na bralne zahteve
- algoritem zagotavlja, da je potrjen zapis trajen in ga bodo prej ali slej izvedli vsi procesi v skupini, ne le tisti, ki so v trenutku potrditve zagotavljali večino

#### Demonstracija delovanja z orodjem Raftscope

- tabela na desni strani
  - v polja se vpisujejo zapisi; zapis je označen s številko obdobja, operacija ni prikazana
  - puščica predstavlja kazalec `nextIndex` in prikazuje mesto v dnevniku, kamor želi voditelj sledilcu vpisati naslednji zapis
  - pika predstavlja kazalec `matchIndex` in prikazuje, do kje se sledilčevi zapisi ujemajo z voditeljevimi
- primer 1: osnovna replikacija
  - vzpostavimo začetno stanje (desni klik, Reload Page in tipka L)
    - voditelj in en sledilec
    - odjemalec je dodal tri zahteve za vpis v shrambo
    - zapisi niso potrjeni (črtkana obroba)
    - podobno stanje lahko dosežemo tudi tako, da počakamo, da procesi izberejo voditelja, nato tri procese ustavimo in kot odjemalec zahtevamo tri vpise v dnevnik (tipka C)
  - zaženemo simulacijo (tipka .)
    - voditelj zapise iz dnevnika pošlje sledilcem
    - na sledilcu se kazalca `nextIndex` in `matchIndex` povečujeta
  - zbudimo sledilca S3 (desni klik, resume)
    - voditelj pošlje potrebne zapise sledilcu
    - ko sledilec S3 potrdi prvi zapis, se obroba na voditelju spremeni v neprekinjeno (zapis potrjen)
    - ob naslednjem pošiljanju zapisa je zapis potrjen tudi na vsakem sledilcu
    - ko je zapis potrjen, bo obstal za vedno, proces lahko posodobi shrambo
  - če je na voditelju mesto, kamor kaže kazalec `nextIndex`, prazno, bo voditelj pošiljal srčni utrip
- primer 2: dodajanje manjkajočih zapisov
  - vzpostavimo začetno stanje (desni klik Reload Page in tipka L)
  - zbudimo sledilca S3 (desni klik, resume)
  - počakamo, da vsi potrdijo zapise
  - ko ni na poti nobenih sporočil, ustavimo simulacijo (tipka .)
  - voditelju S1 dodamo dva nepotrjena zapisa (tipka C)
  - ustavimo voditelja S1 (desni klik, stop)
  - zbudimo sledilca S4 (desni klik, resume)
  - nadaljujemo simulacijo (tipka .)
  - najprej morajo izbrati voditelja: zmaga S2 ali S3, S4 ne more, ker nima dovolj sodobnega dnevnika
  - novi voditelj za vsakega sledilca konzervativno nastavi `matchIndex` na nič (pika skoči na začetek), `nextIndex` pa na mesto za zadnjim zapisom v svojem dnevniku
  - S4 na mestu pred `nextIndex` nima zapisa z enako številko obdobja, kot ga ima voditelj, zato sporočilo zavrne
    - voditelj zmanjša `nextIndex` in pošlje prejšnji zapis
    - ko S4 sporočilo sprejme, voditelj `matchIndex` nastavi na zadnji ujemajoči se zapis in mu enega za drugim pošlje manjkajoče zapise
- primer 3: brisanje nepotrjenih zapisov
  - nadaljevanje primera 2
  - dodamo zapis (tipka C) in počakamo, da ga vsi potrdijo
  - zbudimo S1 (desni klik, resume)
  - S1 ima na mestu pred `nextIndex` zapis z drugo številko obdobja, zato sporočilo zavrne
  - voditelj zmanjšuje `nextIndex`, dokler ne najde zapisa, ki se ujema
  - S1 zavrže zapise, ki se ne ujemajo z voditeljevimi, in jih zamenja z voditeljevimi; ker niso bili potrjeni, se ne izgubi nič, kar je že bilo izvedeno na shrambi
- primer 4: kandidat ne dobi volitev
  - vzpostavimo začetno stanje (tipka L)
  - zbudimo procesa S3 in S4 (desni klik, resume)
  - sprožimo simulacijo (tipka .)
  - počakamo, da vsi delujoči procesi posodobijo dnevnik
  - ustavimo voditelja S1 (desni klik, stop)
  - zbudimo S5 (desni klik, resume)
  - na S5 sprožimo volitve (desni klik na S5, timeout)
  - S5 ima star dnevnik, zato ne dobi glasov od ostalih
  - v ponovnih volitvah zmaga drug kandidat
- primer 5: razdelitev omrežja v dva dela
  - razdelitev simuliramo zaporedno: ustavljeni procesi predstavljajo skupino, ki je ne dosežemo
  - vzpostavimo začetno stanje (desni klik, Reload Page in tipka L)
  - zbudimo procese S3, S4 in S5 (desni klik, resume)
  - nadaljujemo simulacijo (tipka .) in počakamo, da vsi potrdijo zapise
  - omrežje se razdeli: ustavimo simulacijo (tipka .) ter ustavimo S3, S4 in S5 (desni klik, stop)
  - skupina z voditeljem (S1, S2)
    - voditelju S1 dodamo dva zapisa (tipka C) in nadaljujemo simulacijo (tipka .)
    - S1 zapisa pošlje S2, vendar ostaneta nepotrjena (črtkana obroba), saj sta le na dveh od petih procesov
    - S1 ostaja voditelj in pošilja srčne utripe; S2 jih dobiva, zato ne sproži volitev
    - odjemalec potrditve ne dobi
  - večja skupina (S3, S4, S5)
    - ko proti S3, S4 in S5 ni na poti nobenih sporočil, ustavimo simulacijo (tipka .); sporočila na poti lahko tudi uničimo (desni klik na sporočilo in drop)
    - ustavimo S1 in S2 (desni klik, stop) ter zbudimo S3, S4 in S5 (desni klik, resume)
    - nadaljujemo simulacijo (tipka .); ko enemu od procesov poteče časovnik, postane kandidat z višjo številko obdobja in zmaga na volitvah
    - novemu voditelju dodamo dva zapisa (tipka C); zapisa sta potrjena, saj sta na treh od petih procesov
  - omrežje se spet vzpostavi: zbudimo S1 in S2 (desni klik, resume)
    - S1 in S2 od novega voditelja dobita sporočilo z višjo številko obdobja in jo privzameta
    - zapisa 4 in 5 v njunih dnevnikih imata drugo številko obdobja kot voditeljeva, zato ju zavržeta in zamenjata z voditeljevima
    - zapisa, ki ju je odjemalec poslal staremu voditelju, sta izgubljena; ker ju voditelj ni potrdil, odjemalec zahtevi ponovi
  - Raftscope zbujeni proces vedno vrne kot sledilca, zato ne vidimo, kako stari voditelj sestopi, ko dobi sporočilo z višjo številko obdobja
  
### Zagotavljanje odpornosti

- ohranjanje voditeljstva
  - če ne pošilja zapisov, pošilja srčne utripe (sporočila brez zapisov) in s tem sporoča svojo prisotnost
  - dovoljeni časi čakanja na zapis so naključni, da se izognemo več kandidatom na volitvah

- glasovanje
  - če odpove voditelj, skupina izvoli novega
  - ker je za potrditev zapisa dovolj večina, ni nujno, da so shrambe na vseh procesih do konca posodobljene
  - kandidat ne sme zmagati na volitvah, če nima sodobnega dnevnika
    - pri glasovanju proces ne more glasovati za kandidata, ki ima manj sodoben dnevnik kot sam
  - primerjanje dnevnikov
    - med procesoma primerjamo zadnja zapisa v dnevnikih: številko zapisa in številko obdobja
    - če se razlikujeta številki obdobij, je novejši tisti, ki ima višjo številko
    - če sta obdobji enaki, je dnevnik, v katerem je zapis z višjo številko, daljši in bolj posodobljen
  - ker mora za kandidata glasovati večina, je njegov dnevnik vsaj tako sodoben kot dnevniki večine procesov
  - vsak potrjen zapis je na večini procesov, dve večini pa imata vedno vsaj en skupen proces; zato ima nov voditelj vse potrjene zapise
  - nič hudega, če izgubimo nepotrjene zapise, saj z njimi še nismo posodabljali shrambe

- težave v omrežju lahko skupino razbijejo na dva dela
  - dva voditelja v različnih obdobjih
    - stari, ki se ne zaveda izgube sledilcev
      - sporočila, ki jih pošilja stari voditelj, niso potrjena, dnevnik se ne nadgrajuje
      - da ne širi lažnih informacij, mora voditelj ob vsaki bralni zahtevi preveriti, da ima večino
    - novi, izvoljen z večino
  - ko se omrežje spet vzpostavi, bo stari voditelj sestopil (če ne že prej), saj bo dobil sporočilo z višjo številko obdobja

- če voditelj ne uspe dostaviti zapisa (ne dobi potrditve), bo ponovno poskušal, dokler ne uspe
  - ponovno poslan zapis ne škodi: če ima sledilec na istem mestu že zapis z enakim obdobjem, ga ne doda še enkrat
  - podvojene operacije nastanejo, ko zahtevo ponovi odjemalec; to rešujemo z označevanjem zahtev (glej komunikacijo z odjemalci)

- ko sledilec pride nazaj v sistem
  - od voditelja prejme sporočilo z novim zapisom
  - če sledilec ne najde zapisa z istimi podatki, kot so za prejšnji zapis navedeni v sporočilu, sporočilo zavrne, da ne ustvari luknje v dnevniku
  - voditelj zato sledilcu pošlje sporočilo s predhodnim zapisom
  - postopek ponavljata, dokler številka obdobja in številka zapisa nista sprejemljiva za sledilca
  - v primeru, da ima sledilec v dnevniku že nepotrjene zapise, novejše od točke ujemanja, jih pobriše in zamenja z zapisi, ki jih dobi od trenutnega voditelja
  - zapise lahko prejema zaporedno ali v paketu, odvisno od izvedbe

### Dopolnitve, potrebne za produkcijski sistem

- sprememba zgradbe sistema
  - sprememba števila procesov, ki predstavljajo večino
  - procesi v sistemu se morajo uskladiti za spremembo zgradbe sistema
    - dodajanje in odstranjevanje procesov mora iti preko mehanizma soglasja
    - dodamo ukaze, ki se ne nanašajo na samo shrambo

- velikost dnevnika
  - ko ima dnevnik ogromno zapisov, bi posodabljanje shrambe iz nič trajalo zelo dolgo
  - občasno je treba narediti varnostno sliko shrambe (*angl.* checkpoint, snapshot)
  - potem lahko vse zapise v dnevniku, ki so bili s soglasjem potrjeni pred izdelavo varnostne slike, pobrišemo

- komunikacija z odjemalci
  - odjemalec komunicira z voditeljem
  - če voditelj ni znan ali se je spremenil, ga mora vsak proces v sistemu znati preusmeriti na voditelja
  - ponovno pošiljanje sporočil v primeru težav (lahko drugemu voditelju!)
  - razreševanje problema podvojenih zapisov (odjemalec vsa svoja sporočila označuje)

### Raft v jeziku go

- predmet [Distributed systems, MIT, 2020](http://nil.csail.mit.edu/6.824/2020/labs/lab-raft.html)
  - navodila, predloge, testne funkcije
  - Tim Rezelj: [produkcijska verzija in vizualizacija](https://github.com/Timcek/raft)
  - Yunus Kılıç: [koda](https://github.com/yunuskilicdev/distributedsystems) in [razlaga](https://yunuskilicdev.medium.com/raft-consensus-algorithm-implementation-with-go-d0f9bf4472a0)
- [produkcijske knjižnice za jezik go](https://raft.github.io/#implementations)

### Raft v praksi

- shramba stanja etcd v sistemu [Kubernetes](https://kubernetes.io) uporablja algoritem raft
- podatkovna baza [CockroachDB](https://www.cockroachlabs.com/) uporablja algoritem raft na replikacijski plasti
- posrednik sporočil [RabbitMQ](https://www.rabbitmq.com/) uporablja algoritem raft za replikacijo vrst FIFO

### Alternative

- Paxos: multi-paxos, cheap paxos, fast paxos, generalized paxos
- Practical Byzantine Fault Tolerance algorithm (PBFT)
- Proof-of-Stake algorithm (PoS)
- Delegated Proof-of-Stake algorithm (DPoS)

## Primerjava verižne replikacije in replikacije z voditeljem

- pri verižni replikaciji mora pisalna zahteva po verigi do repa in nazaj; to je počasneje kot pri replikaciji z voditeljem, kjer je dovolj, da zahtevo potrdi večina procesov
- pri verižni replikaciji je rep usklajen z vsemi procesi, zato na bralno zahtevo lahko odjemalcu nemudoma odgovori; pri replikaciji z voditeljem mora proces z ostalimi preveriti, ali je še voditelj; verižna replikacija je v tem elementu bistveno bolj odzivna
- če med obdelavo zahteve odpove eden od procesov, mora nadzorna ravnina odpoved najprej zaznati in nato spremeniti verigo; pri replikaciji z voditeljem odpoved sledilca ne vpliva na obdelavo zahteve, dokler deluje večina; ob odpovedi voditelja pa sistem zahtev ne obdeluje, dokler procesi ne izvolijo novega
- verižna replikacija s $p$ procesi preživi izpad $p-1$ procesov, ampak potrebuje zanesljivo nadzorno ravnino; sistem raft preživi $\lfloor (p-1)/2 \rfloor$ izpadov
