# Testiranje programske kode v jeziku Go

Standardna knjižnica Go vsebuje tudi podporo za izvedbo [testiranja](https://pkg.go.dev/testing) programske kode. Za posamezen paket lahko ustvarimo testne funkcije, s katerimi preverimo obnašanje komponent paketa, tako v smislu pravilnosti delovanja kot tudi hitrosti izvajanja.

Znotraj standardne knjižnice Go je na voljo paket `testing`, ki ga uvozimo v datoteki s testno kodo. Datoteki običajno damo ime, sestavljeno iz imena datoteke, ki jo testiramo, in pripone `_test.go`. Za zgled poskusimo ustvariti nekaj testnih funkcij za [paket](../../predavanja/11-posredovanje-sporocil-2/koda/storage/storage.go) `storage`, ki ste ga spoznali na predavanjih. V mapo `storage` dodamo novo datoteko z imenom `storage_test.go`.

Vanjo dodamo testne funkcije, ki preverjajo delovanje paketa `storage`. Datoteka s testno kodo je običajno del paketa `storage`, tako ima testna koda dostop tudi do neizvoženih simbolov paketa. Vsaka testna funkcija ima podpis `func TestXxx(t *testing.T)`, kjer je `Xxx` poljubno ime.

Primer testne funkcije, ki preveri delovanje metod `Create` in `Read` paketa `storage`:
```Go
package storage

import (
	"testing"
)

func TestCreateAndReadAll(t *testing.T) {
	storage := NewTodoStorage()
	todo := Todo{Task: "task1", Completed: false}
	// ustvarimo nov vnos
	if err := storage.Create(&todo, &struct{}{}); err != nil {
		t.Fatalf("create returned error: %v", err)
	}
	// preberemo vse vnose
	got := make(map[string]Todo)
	if err := storage.Read(&Todo{}, &got); err != nil {
		t.Fatalf("read all returned error: %v", err)
	}
	// v shrambi mora biti samo en vnos
	if len(got) != 1 {
		t.Errorf("expected 1 todo, got %d", len(got))
	}
	// preverimo, če se prebrani vnos ujema z ustvarjenim
	if gotTodo, ok := got[todo.Task]; !ok {
		t.Errorf("expected task %q present", todo.Task)
	} else if gotTodo != todo {
		t.Errorf("read todo mismatch: got %+v want %+v", gotTodo, todo)
	}
}
```
V primeru, da obnašanje testiranih komponent odstopa od pričakovanega, sprožimo napako z eno od metod tipa `testing.T`. V zgornjem primeru sta uporabljeni metodi `Fatalf` in `Errorf`. Prva sproži kritično napako, ki ustavi nadaljnje izvajanje testne funkcije, druga pa napako le zabeleži, izvajanje testne funkcije pa se nadaljuje.

Test zaženemo tako, da se premaknemo v mapo `storage` in izvedemo ukaz:
```
go test
```
Izpiše se status izvajanja testa:
```
PASS
ok      test_shrambe/storage 0.531s
```

Dodajmo še eno testno funkcijo, tokrat za metodo `Update`. Ker bomo napake primerjali s funkcijo `errors.Is`, moramo med uvožene pakete dodati še paket `errors`:
```Go
// pomožna funkcija za manj ponavljanja v testnih funkcijah
func newStorageWithTodos(t *testing.T, todos ...Todo) *TodoStorage {
	t.Helper() // označi funkcijo kot pomožno
	storage := NewTodoStorage()
	for _, td := range todos {
		if err := storage.Create(&td, &struct{}{}); err != nil {
			t.Fatalf("create failed for %v: %v", td.Task, err)
		}
	}
	return storage
}

func TestUpdate(t *testing.T) {
	// skupna shramba za vse podteste
	storage := newStorageWithTodos(t,
		Todo{Task: "a", Completed: false},
		Todo{Task: "b", Completed: true},
	)
	// tabela testnih primerov: ime, vhod in pričakovana napaka
	tests := []struct {
		name    string
		todo    Todo
		wantErr error
	}{
		{name: "set completed", todo: Todo{Task: "a", Completed: true}},
		{name: "set not completed", todo: Todo{Task: "b", Completed: false}},
		{name: "missing task", todo: Todo{Task: "missing", Completed: true}, wantErr: ErrorNotFound},
		{name: "empty task", todo: Todo{Task: "", Completed: true}, wantErr: ErrorNotFound},
	}
	// za vsak primer v tabeli ustvarimo podtest
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel() // podtesti se izvajajo sočasno
			err := storage.Update(&tc.todo, &struct{}{})
			if !errors.Is(err, tc.wantErr) {
				t.Fatalf("Update(%+v): got error %v, want %v", tc.todo, err, tc.wantErr)
			}
			if tc.wantErr != nil {
				return
			}
			got := make(map[string]Todo)
			if err := storage.Read(&Todo{Task: tc.todo.Task}, &got); err != nil {
				t.Fatalf("read after update: %v", err)
			}
			if got[tc.todo.Task] != tc.todo {
				t.Errorf("got %+v, want %+v", got[tc.todo.Task], tc.todo)
			}
		})
	}
}
```

Pomožna funkcija `newStorageWithTodos` pripravi shrambo z vnaprej podanimi vnosi. Klic `t.Helper()` jo označi kot pomožno funkcijo. Če v njej pride do napake, Go v izpisu navede vrstico v testni funkciji, ki jo je poklicala, in ne vrstice znotraj pomožne funkcije. Tako hitreje ugotovimo, kateri test je odpovedal.

Test `TestUpdate` je zapisan kot tako imenovani tabelarični test (angl. *table-driven test*), ki je v jeziku Go zelo pogost vzorec. Testne primere zapišemo v rezino struktur, kjer ima vsak primer ime, vhodne podatke in pričakovani rezultat, nato pa se z zanko sprehodimo čez tabelo. Nov testni primer tako dodamo z eno vrstico v tabeli, ne da bi ponavljali kodo za preverjanje. V našem primeru preverjamo posodobitev obstoječih vnosov, posodobitev vnosa, ki ne obstaja, in robni primer s praznim imenom naloge.

Za vsak primer z metodo `Run` ustvarimo ločen podtest z imenom iz tabele. Na ta način dobimo preglednejši izpis testiranja, saj takoj vidimo, kateri primer je odpovedal. Klic `t.Parallel()` označi podtest kot vzporeden, zato se podtesti izvajajo sočasno in hkrati dostopajo do iste shrambe. Ker vrstni red izvajanja vzporednih podtestov ni določen, mora vsak primer delati s svojim vnosom, sicer bi bil rezultat testa odvisen od naključja.

Sedaj imamo že dve testni funkciji. Da dobimo izpis po posameznih testnih funkcijah in ne samo končnega statusa, lahko test poženemo z ukazom:
```
go test -v
```
in dobimo podrobnejši izpis:
```
=== RUN   TestCreateAndReadAll
--- PASS: TestCreateAndReadAll (0.00s)
=== RUN   TestUpdate
=== RUN   TestUpdate/set_completed
=== PAUSE TestUpdate/set_completed
=== RUN   TestUpdate/set_not_completed
=== PAUSE TestUpdate/set_not_completed
=== RUN   TestUpdate/missing_task
=== PAUSE TestUpdate/missing_task
=== RUN   TestUpdate/empty_task
=== PAUSE TestUpdate/empty_task
=== CONT  TestUpdate/set_completed
=== CONT  TestUpdate/empty_task
=== CONT  TestUpdate/missing_task
=== CONT  TestUpdate/set_not_completed
--- PASS: TestUpdate (0.00s)
    --- PASS: TestUpdate/set_completed (0.00s)
    --- PASS: TestUpdate/empty_task (0.00s)
    --- PASS: TestUpdate/missing_task (0.00s)
    --- PASS: TestUpdate/set_not_completed (0.00s)
PASS
ok      test_shrambe/storage 1.272s
```
Vrstice z oznakama `PAUSE` in `CONT` kažejo, da se je vzporedni podtest ob klicu `t.Parallel()` ustavil in nadaljeval šele, ko so bili pripravljeni vsi podtesti. Nato so se izvedli sočasno, v poljubnem vrstnem redu.

Ko do skupnih podatkov sočasno dostopa več gorutin in vsaj ena od njih podatke spreminja, brez ustrezne sinhronizacije pride do tveganega stanja (angl. *data race*). Go ima za iskanje tveganih stanj vgrajen detektor, ki ga vklopimo s stikalom `-race`:
```
go test -race
```
Detektor med izvajanjem testov spremlja vse dostope do pomnilnika in javi napako, če dve gorutini dostopata do istega podatka brez sinhronizacije. Ker podtesti v `TestUpdate` sočasno kličejo metode iste shrambe, test ob vklopljenem detektorju preverja tudi, ali shramba pravilno uporablja ključavnico.

Preizkusimo, kaj se zgodi, če iz metode `Update` odstranimo klica `tds.lock.Lock()` in `defer tds.lock.Unlock()`. Detektor javi tvegano stanje (izpis je skrajšan):
```
==================
WARNING: DATA RACE
Read at 0x00c0000287e0 by goroutine 12:
  runtime.mapaccess2_faststr()
  test_shrambe/storage.(*TodoStorage).Update()
  test_shrambe/storage.TestUpdate.func1()
  ...

Previous write at 0x00c0000287e0 by goroutine 10:
  runtime.mapassign_faststr()
  test_shrambe/storage.(*TodoStorage).Update()
  test_shrambe/storage.TestUpdate.func1()
  ...
==================
--- FAIL: TestUpdate (0.00s)
    --- FAIL: TestUpdate/missing_task (0.00s)
```
Iz izpisa razberemo, da je gorutina 12 v metodi `Update` brala iz slovarja, v katerega je gorutina 10 prej pisala, ne da bi bila dostopa med seboj sinhronizirana. Detektor najde le tvegana stanja, do katerih med testom res pride, zato ne zazna vsake napake ob vsakem zagonu. Zaradi tega je test smiselno pognati večkrat, na primer s stikalom `-count=10`.

## Pokritost kode

S stikalom `-cover` izmerimo še pokritost kode, torej delež stavkov paketa, ki so se med testiranjem vsaj enkrat izvedli:
```
go test -cover
```
Visoka pokritost pomeni le, da se je koda izvedla, ne pa tudi, da deluje pravilno.

## Testi Fuzz

Go pozna tudi tako imenovane teste *Fuzz*, ki so predvsem namenjeni lovljenju robnih primerov. Go na podlagi začetnih semen samodejno generira nove testne podatke. Ti testi imajo predpono `Fuzz`. Dodajmo test `Fuzz` za kombinacijo metod `Create`, `Read` in `Delete`:
```Go
func FuzzCreateReadDelete(f *testing.F) {
	// seme za generiranje vhodnih podatkov
	f.Add("seed", false)
	f.Fuzz(func(t *testing.T, task string, completed bool) {
		storage := NewTodoStorage()
		todo := Todo{Task: task, Completed: completed}
		if err := storage.Create(&todo, &struct{}{}); err != nil {
			t.Fatalf("create failed: %v", err)
		}
		got := make(map[string]Todo)
		if err := storage.Read(&Todo{Task: task}, &got); err != nil {
			t.Fatalf("read failed: %v", err)
		}
		if len(got) != 1 {
			t.Fatalf("expected one entry, got %d", len(got))
		}
		if got[task].Completed != completed {
			t.Fatalf("completion mismatch: got %v want %v", got[task].Completed, completed)
		}
		if err := storage.Delete(&Todo{Task: task}, &struct{}{}); err != nil {
			t.Fatalf("delete failed: %v", err)
		}
		if err := storage.Read(&Todo{Task: task}, &got); !errors.Is(err, ErrorNotFound) {
			t.Fatalf("expected not found after delete, got %v", err)
		}
	})
}
```

Z metodo `Add` dodamo vhod v korpus semen. Fuzzer semena nato naključno spreminja (mutira) in tako generira nove testne podatke. Tipi argumentov metode `Add` se morajo ujemati s parametri funkcije, ki jo podamo metodi `Fuzz` (za parametrom `*testing.T`). V našem primeru bomo naključno generirali imena nalog `task` in njihovo stanje `completed`.

Če paket testiramo samo z ukazom `go test` (brez stikala `-fuzz`), se funkcija izvede le za dodana semena. Fuzzer zaženemo z ukazom:
```
go test -fuzz=FuzzCreateReadDelete
```
Stikalo `-fuzz` sprejme regularni izraz, ki se mora ujemati z imenom natanko enega testa `Fuzz` v paketu. Testiranje se bo izvajalo neskončno dolgo oziroma dokler ne najde napake. Čas lahko omejimo s stikalom `-fuzztime`:
```
go test -fuzz=FuzzCreateReadDelete -fuzztime=5s
```

## Testi zmogljivosti

Včasih nas zanima čas izvajanja posameznih delov kode. V pomoč so nam testi zmogljivosti. Ti imajo predpono `Benchmark`. Dodajmo test, ki preveri hitrost izvajanja metode `Create`:
```Go
func BenchmarkCreate(b *testing.B) {
	storage := NewTodoStorage()
	i := 0
	for b.Loop() {
		i++
		if err := storage.Create(&Todo{Task: fmt.Sprintf("task-%d", i)}, &struct{}{}); err != nil {
			b.Fatalf("create failed: %v", err)
		}
	}
}
```
Go samodejno nastavi ustrezno število ponovitev klicev metode `Create`, da zagotovi zanesljivost meritev. Merjenje časa se začne ob prvem klicu metode `b.Loop()`, zato priprava shrambe pred zanko ni vključena v meritev.

Test poženemo z ukazom:
```
go test -bench .
```
in dobimo izpis:
```
goos: windows
goarch: amd64
pkg: test_shrambe/storage
cpu: 11th Gen Intel(R) Core(TM) i7-1165G7 @ 2.80GHz
BenchmarkCreate-8        3159963               338.1 ns/op
PASS
ok      test_shrambe/storage 3.447s
```
Iz zgornjega izpisa razberemo, da se je zanka ponovila 3.159.963-krat, pri čemer je posamezna ponovitev v povprečju trajala 338,1 ns.

Če dodamo stikalo `-benchmem`, izpis vsebuje še podatke o porabi pomnilnika:
```
go test -bench . -benchmem
```
```
BenchmarkCreate-8        3166201               345.4 ns/op     151 B/op          2 allocs/op
```
Stolpec `B/op` pove, koliko bajtov pomnilnika se v povprečju dodeli v eni ponovitvi, stolpec `allocs/op` pa, koliko dodeljevanj pomnilnika se pri tem zgodi. V našem primeru pomnilnik porabita predvsem sestavljanje imena naloge s funkcijo `fmt.Sprintf` in sprotno večanje slovarja v shrambi.

## Domače naloge tokrat ni!
