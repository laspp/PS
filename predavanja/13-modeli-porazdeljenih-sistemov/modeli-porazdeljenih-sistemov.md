# Modeli porazdeljenih sistemov [UDS:6, CDS:2.3]

- z modelom podamo pričakovanja o obnašanju sistema
- ključni elementi obnašanja sistema so povezave v omrežju, obnašanje procesov in čas
- povezave so lahko točka-točka (*angl.* point-to-point) ali eden-vsem, razširjanje (*angl.* broadcast); pri modeliranju se lahko omejimo na točka-točka

- modeli povezav v omrežju
  - povezava s sprejemljivimi izgubami (*angl.* fair-loss link) predpostavlja, da se sporočila lahko izgubijo in podvajajo; če pošiljatelj sporočilo pošilja neprestano, bo to prej ali slej prišlo do prejemnika (UDP)
  - zanesljiva povezava (*angl.* reliable link) predpostavlja, da je sporočilo dostavljeno točno enkrat, brez izgube ali podvajanja; zanesljivo povezavo dobimo, če pri povezavi s sprejemljivimi izgubami pošiljatelj ponavlja pošiljanje, dokler ne dobi potrditve, prejemnik pa podvojena sporočila zavrže (TCP)
  - overovljena zanesljiva povezava (*angl.* authenticated reliable link) je zanesljiva povezava, nadgrajena z mehanizmi za overovitev pošiljatelja (TLS)

- modeli obnašanja procesov
  - bizantinski model ali proces s poljubno napako (*angl.* arbitrary fault) predpostavlja, da lahko proces na nek način odstopa od algoritma (hrošči, okvare, zlonamerni posegi); procesi se lahko dogovorijo, če je pokvarjenih manj kot tretjina
  - obnovljivi proces (*angl.* crash-recovery) predpostavlja, da proces ne odstopa od algoritma, ampak se lahko kadar koli zruši in ponovno zažene, pri čemer izgubi stanje pomnilnika
  - neobnovljivi proces (*angl.* crash-stop) predpostavlja, da proces ne odstopa od algoritma, vendar se ob sesutju ne vzpostavi nazaj; primeren za modeliranje napak strojne opreme

- modeliranje časa
  - sinhroni model predpostavlja, da se posredovanje sporočila vedno zaključi v danem časovnem okviru; ni preveč realističen za porazdeljene sisteme (preobremenjenost omrežja, sproščanje pomnilnika, razvrščanje niti)
  - asinhroni model predpostavlja, da posredovanje sporočila ali izvajanje procesa traja neomejen čas; algoritmi, zgrajeni na tem modelu, so zelo robustni; mnogih problemov ni mogoče rešiti ob tej predpostavki
  - delno sinhroni model predpostavlja, da se sistem večino časa obnaša sinhrono, za končna, a neznano dolga obdobja pa asinhrono; je najprimernejši za modeliranje realnih porazdeljenih sistemov

- v nadaljevanju bomo večinoma predpostavili, da imamo povezave s sprejemljivimi izgubami, obnovljive procese in delno sinhrono obnašanje

- modeli na primerih [CDS:2.1, CDS:2.2]

  - povezava s sprejemljivimi izgubami: problem dveh generalov
    - vojski dveh generalov oblegata mesto; zmagata samo, če napadeta hkrati; če napade samo ena, izgubi
    - generala se o času napada dogovarjata s sporočili, ki jih nosi sel; sla lahko sovražnik zajame, zato sporočilo ne pride do drugega generala (povezava s sprejemljivimi izgubami)
    - general, ki pošlje zadnje sporočilo, nikoli ne ve, ali je prispelo, zato gotovega dogovora ne dosežemo s še tako velikim številom sporočil
    - verjetnost uspeha povečamo, če general isto sporočilo pošlje z več sli hkrati, gotovosti pa ne dosežemo nikoli
    - v praksi problem obidemo tako, da je dejanje mogoče razveljaviti

    <img src="slike/dva-generala.png" width="90%"/>

  - bizantinski model procesa: problem bizantinskih generalov
    - povezave so zanesljive, nekateri generali pa so izdajalci in drugim pošiljajo različna sporočila
    - zvesti generali se morajo dogovoriti za isti načrt
    - dogovor je mogoč, če je izdajalcev manj kot tretjina
    - primer s tremi generali, med katerimi je en izdajalec

      <img src="slike/bizantinski-generali.png" width="90%"/>

      - dogovor ni mogoč, saj general 3 ne more ločiti, ali mu laže general 1 ali general 2

    - primer s štirimi generali, med katerimi je en izdajalec
      - general 1 pošlje ukaz generalom 2, 3 in 4
      - vsak od generalov 2, 3 in 4 prejeti ukaz posreduje drugima dvema
      - vsak od njih ima tako tri ukaze in izbere večinskega
        - če je izdajalec general 4, zvesta generala 2 in 3 dobita dvakrat pravi ukaz in enkrat lažnega, zato oba izbereta ukaz generala 1
        - če je izdajalec general 1 in pošlje različne ukaze (generaloma 2 in 3 napad, generalu 4 umik), zvesti generali ukaze pošteno posredujejo; vsi ostali generali dobijo enake ukaze in izberejo istega (večinskega)


## Zaznavanje napak [UDS:7, CDS:1.3, CDS:2.4]

- pri posredovanju sporočila gre lahko kaj narobe: sporočilo ne prispe do prejemnika, prejemnik se zruši, potrditev ne pride do pošiljatelja, sporočilo ali potrditev sta lahko zakasnjena zaradi zasičenosti omrežja ali preobremenjenega prejemnika

  <img src="slike/sporocanje-napake.png" width="75%"/>

- pošiljatelj teh primerov ne loči med seboj: ve samo, da potrditve ni
- rešitve:
  - v najslabšem primeru bo pošiljatelj čakal v nedogled
  - pošiljatelj po izteku časovne omejitve sklepa, da prejemnik ni dosegljiv, in zaključi z napako ali ponovi posredovanje sporočila; koliko časa čakati? prekratka omejitev povzroča lažne napake, predolga upočasni odziv
  - ponovno posredovanje je varno samo za idempotentne zahteve (ponovna izvedba ne spremeni rezultata) ali če prejemnik prepozna podvojene zahteve (npr. po enolični oznaki zahteve)

- robustni sistemi (sistemi, odporni na napake)
  - robusten sistem je načrtovan tako, da deluje kljub določenim odpovedim
    - diskovna polja (RAID)
    - porazdeljeni datotečni sistemi (Ceph)
  - izogibanje posameznim točkam odpovedi (*angl.* single point of failure)
    - če imamo eno stikalo, nam nič ne pomaga pet vozlišč, povezanih nanj
    - internet se ne bo ustavil, če izpade posamezno vozlišče ali usmerjevalnik
  - prvi korak je zaznavanje možnih napak

- zaznavanje napak v porazdeljenem sistemu
  - za procese, ki komunicirajo redkeje, je dovolj, da težavo zaznamo ob pošiljanju sporočila
  - za procese, ki pogosto komunicirajo, povezavo raje neprestano preverjamo
    - pošiljanje periodičnih zahtev in potrjevanje (*angl.* ping); te pošiljamo tudi potem, ko prejemnik ni dosegljiv; na ta način ugotovimo, kdaj je spet na voljo
    - srčni utrip (*angl.* heartbeat) pošilja vsaka stran posebej; ko signala dlje časa ne dobimo, sklepamo, da je povezava padla
  - idealni detektor napak (proces označi za zrušen natanko tedaj, ko se je zrušil) obstaja samo v sinhronem sistemu z neobnovljivimi procesi in zanesljivimi povezavami
  - v delno sinhronem sistemu idealnega detektorja napak ni, niti za neobnovljive procese: če proces ne odgovori pravočasno, ne vemo, ali se je zrušil ali je le počasen; v praksi zato proces po izteku časovne omejitve označimo za zrušen; ko se proces spet oglasi, odločitev popravimo in časovno omejitev podaljšamo, zato se detektor sčasoma ne moti več – tak detektor je končno idealen (*angl.* eventually perfect)