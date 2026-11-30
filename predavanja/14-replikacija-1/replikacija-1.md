# Replikacija podatkov [UDS:10]

- eden najpomembnejših elementov porazdeljenega sistema
- vzdrževanje kopije podatkov na več procesih
- z replikacijo
  - povečamo zanesljivost (dostopnost) storitev
  - izboljšamo raztegljivost in odzivnost sistema
- primeri uporabe:
  - porazdeljene podatkovne baze
  - porazdeljeni datotečni sistemi
- motivacija
  - imamo porazdeljeno shrambo, do katere dostopajo odjemalci, ki v shrambo pišejo ali iz nje berejo
  - za odjemalca mora biti nepomembno, ali je shramba sestavljena iz enega procesa ali iz skupine procesov
    - vsak odjemalec mora prebrati isto vrednost, ne glede na to, s katerega procesa v porazdeljeni shrambi bere
  - da to dosežemo, morajo strežniki soglašati o stanju shrambe
  - soglasje (*angl.* consensus) je dogovor o skupnem stanju sistema
    - soglasje je trivialno doseči z enim procesom, vendar rešitev ni odporna na napake (posamezna točka odpovedi)
    - potrebujemo replikacijo; dovolj je, če soglaša večina procesov
  - izziv je, kako zagotoviti odpornost na napake – imeti skladne replike kljub izpadom omrežja in procesov
- replikacija s končnim avtomatom
  - vsak proces modeliramo kot končni avtomat
  - končni avtomat ima
    - množico jasno definiranih stanj
    - množico vhodov
    - množico izhodov
    - funkcijo, ki iz trenutnega stanja in vhoda določi novo stanje
    - funkcijo, ki pri danem stanju določi izhod
    - definirano začetno stanje
  - deterministični končni avtomat
    - več kopij istega avtomata začne v začetnem stanju
    - če sprejemajo vhode v enakem zaporedju, bodo prehajali čez ista stanja in generirali enake izhode
  - pri zagotavljanju odpornosti na napake je determinizem nujno potreben
    - vzemimo, da vsi delujoči procesi dobijo enake vhode v enakem zaporedju
    - če je en končni avtomat pokvarjen, bo drugače prehajal čez stanja in imel drugačne izhode
    - če se končni avtomat (proces) ob napaki zaustavi, odjemalcu zadošča odgovor katerega koli delujočega procesa, zato je za odpornost na $f$ napak dovolj $f+1$ končnih avtomatov
    - pri delno sinhronem sistemu potrebujemo delujočo večino, torej $2f+1$ procesov; to velja tudi za obnovljive procese, ki stanje shranjujejo v trajni pomnilnik
    - v delno sinhronem sistemu mora ob $f$ napakah ostati delujoča večina, da se lahko procesi dogovorijo o zaporedju vhodov, zato potrebujemo $2f+1$ procesov; to velja tudi za obnovljive procese, ki stanje shranjujejo v trajni pomnilnik
    
  - primer:
    - en proces, voditelj, s sporočili razširja operacije na shrambi
    - procesi sledilci sprejete operacije izvedejo v enakem zaporedju
    - ker je končni avtomat determinističen, bo stanje sledilcev na koncu enako stanju voditelja
    - na primer shramba CRUD z operacijami `create(ključ, vrednost)`, `read(ključ)`, `update(ključ, vrednost)` in `delete(ključ)`

## Verižna replikacija [UDS:10.4]

- pogosto uporabljana rešitev za replikacijo
- dve ravnini
  - podatkovno ravnino (*angl.* data plane) sestavljajo procesi, ki skrbijo za replikacijo
  - nadzorno ravnino (*angl.* control plane) pa procesi, ki skrbijo za odpornost na napake

  <img src="slike/replikacija-verizna.png" width="90%" />

- podatkovna ravnina
  - procesi so nanizani v verigo: prvi proces v verigi je glava, sledijo vmesni procesi, zadnji je rep
  - delovanje
    - odjemalci zahteve za vpis pošiljajo glavi
    - glava vsak zapis označi z enolično oznako (zaporedno številko)
    - glava posodobi svoje stanje in posreduje zahtevo naslednjemu procesu v verigi
    - proces posodobi svoje stanje in zahtevo posreduje nasledniku
    - ko zahteva pride do repa, ta posodobi svoje stanje in predhodniku pošlje potrditev; šele ko je zapis potrjen, je na voljo za bralne dostope
    - vmesni procesi posredujejo potrditve predhodnikom
    - ko potrditev pride do glave, ta obvesti odjemalca o uspešnem vpisu
    - v osnovni različici bralne zahteve obdeluje samo rep; rep ima samo potrjene zapise, zato na bralno zahtevo lahko odjemalcu takoj odgovori      
  - algoritem zagotavlja strogo skladnost, tudi ob odpovedih procesov, če nadzorna ravnina pravilno preuredi verigo
  - če verigo sestavlja $p$ procesov, bo sistem deloval kljub odpovedi $p-1$ procesov
- nadzorna ravnina
  - nadzoruje stanje procesov na podatkovni ravnini
  - v primeru, da zazna odpoved enega od procesov, ga odstrani iz verige
    - če odpove glava, jo nadzorna ravnina zamenja z naslednjim procesom v verigi in obvesti odjemalce o spremembi
      - če je glava pred odpovedjo posodobila svojo shrambo, ni pa uspela poslati sporočila, naslednji procesi v verigi niso poslali potrditve; ker zato odjemalec ni dobil potrditve, je ponovno poslal zahtevo; posodobljene shrambe ne vidijo ostali odjemalci, saj zahteva ni prišla do repa
    - če odpove rep, ga nadzorna ravnina zamenja s predhodnim procesom v verigi in obvesti odjemalce o spremembi
      - ker je vsak predhodnik dobil vse posodobitve, ki jih je dobil rep, lahko nemoteno streže odjemalcem      
      - če je prišlo do odpovedi po posodobitvi shrambe in pred pošiljanjem potrditve, so zapisi shranjeni v shrambi, le odjemalec tega ne ve; po preteku časa bo še enkrat poslal zahtevo; da je veriga ne izvede dvakrat, odjemalec zahtevi doda enolično oznako, po kateri glava prepozna ponovljeno zahtevo
      - posodobitve, ki jih stari rep še ni potrdil, novi rep potrdi in pošlje potrditve nazaj po verigi
    - če odpove vmesni proces, mora nadzorna ravnina povezati njegovega predhodnika in naslednika
      - lahko je proces posodobil svojo lokalno shrambo, ni pa zahteve posredoval nasledniku
      - naslednik mora zato nadzorni ravnini poslati zaporedno številko zadnjega sporočila, da mu novi predhodnik lahko pošlje manjkajoče vpise
      - novi predhodnik mora nadzorni ravnini poslati zaporedno številko zadnje potrditve, da mu naslednik lahko pošlje manjkajoče potrditve
  - dodajanje novih procesov v verigo
    - najenostavneje na rep
    - novi rep je treba najprej uskladiti s starim repom
  - tudi nadzorna ravnina mora biti odporna na napake – soglasje (algoritem raft)
    - če nadzorno ravnino sestavlja $C$ procesov, lahko sistem tolerira do $\lfloor (C-1)/2\rfloor$ napak
- verižna replikacija ima malo vrst napak, ki jih dokaj enostavno razrešimo
- optimizacija
  - bralne zahteve lahko porazdelimo na vse procese
    - zapis je ob sprejemu zahteve za vpis označen kot umazan
    - ko proces od naslednika dobi potrditev, zapis razume kot potrjen in ga označi kot čistega
    - pri bralni zahtevi bo proces vrnil zapis, če ni označen kot umazan; če je označen kot umazan, prosi rep za številko zadnje potrjene različice in vrne to različico iz svoje shrambe
  - pri pisalnih zahtevah moramo po verigi do repa in nazaj, kar vzame precej časa
  - pisanje lahko pospešimo, če zahteve obdelujemo cevovodno
    - v tem primeru označevanje zapisov umazan/čist ni dovolj (dve zaporedni sporočili za isti ključ sta označili zapis za ta ključ umazan, vendar ga bo že prva potrditev naredila čistega, kar ni prav – branje iz repa bo lahko vrnilo drugo različico kot branje iz drugih procesov)
    - problem rešimo tako, da bit umazan/čist nadomestimo z uvedbo različic zapisov

  <img src="slike/replikacija-verizna-umazan-zapis.png" width="70%" />
