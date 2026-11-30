# Uporaba gRPC v programskem jeziku Go

[gRPC](https://grpc.io/) je Googlovo prenosljivo odprtokodno ogrodje za klice oddaljenih metod. Za prenos podatkov uporablja protokol HTTP/2, pri čemer podatke kodira z binarnim formatom [Protocol Buffers](https://protobuf.dev/).

Na [primeru kode](../../predavanja/11-posredovanje-sporocil-2/koda/grpc/), ki ste jo obravnavali na predavanjih, si poglejmo, kako dodamo novo metodo v strežnik CRUD. V strežnik bomo dodali metodo `ReadAll`, ki bo vrnila vse vnose v shrambi.

Uporabili bomo pristop s podatkovnimi tokovi. gRPC pozna štiri vrste klicev oddaljenih metod:
- **unarni klic** (`rpc M(Zahteva) returns (Odgovor)`): odjemalec pošlje eno zahtevo in prejme en odgovor; tako delujejo metode `Create`, `Read`, `Update` in `Delete`;
- **tok strežnika** (`rpc M(Zahteva) returns (stream Odgovor)`): odjemalec pošlje eno zahtevo, strežnik pa vrne tok sporočil;
- **tok odjemalca** (`rpc M(stream Zahteva) returns (Odgovor)`): odjemalec pošlje tok sporočil, strežnik pa vrne en odgovor;
- **dvosmerni tok** (`rpc M(stream Zahteva) returns (stream Odgovor)`): odjemalec in strežnik si neodvisno drug od drugega izmenjujeta sporočila.

Tokovi so uporabni, kadar želimo med odjemalcem in strežnikom prenesti večje število sporočil.

Izhodiščna koda je v mapi [koda/predloga](./koda/predloga/).
```
koda/predloga/
├── go.mod                  modul todo
├── cmd/
│   ├── server/main.go      strežnik gRPC
│   └── client/main.go      odjemalec gRPC
├── proto/todopb/
│   ├── todo.proto          opis sporočil in storitev
│   ├── generate.go         direktiva za ustvarjanje kode (go generate)
│   ├── todo.pb.go          ustvarjena koda (sporočila)
│   └── todo_grpc.pb.go     ustvarjena koda (strežnik in odjemalec gRPC)
└── storage/                shramba nalog
```

Najprej si namestimo prevajalnik `protoc` za Protocol Buffers. Navodila za različne operacijske sisteme so na strani [Protocol Buffer Compiler Installation](https://protobuf.dev/installation/). Nato namestimo še gRPC po [navodilih](https://grpc.io/docs/languages/go/quickstart/).
Če smo na gruči Arnes, sta Go in Protocol Buffers že nameščena; naložimo le modula `Go` in `protobuf` (oba naložita zadnjo nameščeno različico):

```bash
$ module load Go
$ module load protobuf
```

Če tega še nismo storili, moramo (samo prvič) namestiti vtičnika prevajalnika `protoc` za **Go** (`protoc-gen-go` in `protoc-gen-go-grpc`):

```bash
$ go install google.golang.org/protobuf/cmd/protoc-gen-go@latest
$ go install google.golang.org/grpc/cmd/protoc-gen-go-grpc@latest
```

Nato mapo z nameščenimi vtičniki dodamo v sistemsko pot, da ju bo `protoc` našel:
```bash
$ export PATH="$PATH:$(go env GOPATH)/bin"
```

Posodobimo opisno datoteko `proto/todopb/todo.proto`, kjer so definirane storitve našega strežnika. V datoteko dodamo novo metodo `ReadAll`:
```protobuf
service CRUD {
    rpc Create(Todo) returns (google.protobuf.Empty);
    rpc Read(Todo) returns (TodoStorage);
    rpc Update(Todo) returns (google.protobuf.Empty);
    rpc Delete(Todo) returns (google.protobuf.Empty);
    // nova metoda ReadAll
    rpc ReadAll(google.protobuf.Empty) returns (stream Todo);
}
```

Nova metoda ne potrebuje argumentov, gRPC pa zahteva natanko enega, zato uporabimo vgrajeni tip `google.protobuf.Empty`, ki predstavlja prazno sporočilo. Metoda vrača tok sporočil (stream) tipa `Todo`.

Sedaj uporabimo prevajalnik za pretvorbo opisne datoteke `.proto` v kodo, ki jo uvozimo v Go. Ukaz za prevajanje je zapisan v datoteki `proto/todopb/generate.go` v obliki direktive `//go:generate`:
```go
//go:generate protoc --go_out=. --go_opt=paths=source_relative --go-grpc_out=. --go-grpc_opt=paths=source_relative todo.proto
```
Ukaz `go generate` poišče take direktive v paketih modula in jih izvede v mapi paketa, v katerem so zapisane. V korenu modula (mapa `predloga`) zato poženemo:
```bash
$ go generate ./...
```

Prevajalnik ustvari datoteki `todo.pb.go` in `todo_grpc.pb.go`. Prva vsebuje vse potrebne metode in podatkovne tipe za kodiranje in dekodiranje sporočil. Druga definira vmesnika strežnika in odjemalca gRPC.

## Strežnik

Najprej dopolnimo kodo strežnika, ki se nahaja v datoteki `cmd/server/main.go`, in dodamo implementacijo naše nove metode `ReadAll`.
V datoteki `proto/todopb/todo_grpc.pb.go` najdemo deklaracijo metode v vmesniku `CRUDServer`:

```go
ReadAll(*emptypb.Empty, grpc.ServerStreamingServer[Todo]) error
```
Metoda sprejme dva argumenta: prvi je prazno sporočilo (takega smo definirali pri opisu metode), drugi pa je vmesnik za podatkovni tok, ki vključuje metodo `Send`, s pomočjo katere bomo pošiljali podatke odjemalcu.

Na koncu datoteke `cmd/server/main.go` pripravimo telo metode `ReadAll`:
```go
func (s *serverCRUD) ReadAll(e *emptypb.Empty, stream grpc.ServerStreamingServer[todopb.Todo]) error {
	dict := make(map[string](storage.Todo))
	if err := s.todoStore.Read(&storage.Todo{}, &dict); err != nil {
		return err
	}
	for _, todo := range dict {
		todoPb := &todopb.Todo{Task: todo.Task, Completed: todo.Completed}
		if err := stream.Send(todoPb); err != nil {
			return err
		}
	}
	return nil
}
```
V metodi najprej ustvarimo prazen slovar, ki bo hranil vse vnose, ki jih želimo poslati odjemalcu. Nato preberemo vse vnose iz pomnilniške shrambe ter jih zaporedoma pošljemo odjemalcu.

## Odjemalec

Dopolnimo še kodo odjemalca v datoteki `cmd/client/main.go`. Najprej dodajmo še en vnos v našo shrambo:
```go
lecturesCreate := todopb.Todo{Task: "predavanja", Completed: false}
lecturesUpdate := todopb.Todo{Task: "predavanja", Completed: true}
homeworkCreate := todopb.Todo{Task: "domača naloga", Completed: true} // dodamo domačo nalogo
practicals := todopb.Todo{Task: "vaje", Completed: false}
readAll := todopb.Todo{Task: "", Completed: false}
```

Odstranimo naslednji odsek kode, ki izpiše vsebino shrambe na strežniku, in ga nadomestimo z dodajanjem novega vnosa v shrambo:
```go
// preberemo vse zapise
//	fmt.Print("8. Read *: ")
//	if response, err := grpcClient.Read(contextCRUD, &readAll); err == nil {
//		fmt.Println(response.Todos, ": done")
//	} else {
//		panic(err)
//	}

// ustvarimo zapis
fmt.Print("8. Create: ")
if _, err := grpcClient.Create(contextCRUD, &homeworkCreate); err != nil {
    panic(err)
}
fmt.Println("done")
```

Sedaj uporabimo našo novo oddaljeno metodo in izpišimo vse vnose v shrambi na strežniku. Najprej poiščemo prototip metode v datoteki `proto/todopb/todo_grpc.pb.go`:
```go
ReadAll(ctx context.Context, in *emptypb.Empty, opts ...grpc.CallOption) (grpc.ServerStreamingClient[Todo], error)
```
Metoda sprejme trenutni kontekst, prazno sporočilo ter neobvezne možnosti klica, ki jih v našem primeru ne potrebujemo. Metoda vrne vmesnik `grpc.ServerStreamingClient[Todo]`, ki ima naslednjo definicijo:
```go
type ServerStreamingClient[Res any] interface {
    Recv() (*Res, error)
    ClientStream
}
```
Vmesnik vsebuje metodo `Recv`, ki služi prejemanju sporočil po podatkovnem toku. Ko strežnik pošlje vsa sporočila, `Recv` vrne napako `io.EOF`. Naslednji odsek kode prebere vse vnose v shrambi strežnika in jih izpiše:

```go
// preberemo vse zapise prek toka
fmt.Println("9. Read *:")
if stream, err := grpcClient.ReadAll(contextCRUD, &emptypb.Empty{}); err == nil {
    for {
        todo, err := stream.Recv()
        if err == io.EOF {
            break
        }
        if err != nil {
            panic(err)
        }
        fmt.Println(todo)
    }
} else {
    panic(err)
}
fmt.Println("done")
```

**Napake gRPC:** strežnik v predlogi napake shrambe s funkcijo `toStatus` pretvori v standardne napake gRPC (paketa `google.golang.org/grpc/status` in `google.golang.org/grpc/codes`). Če vnos ne obstaja, vrne napako s kodo `codes.NotFound`. Odjemalec kodo napake prebere s funkcijo `status.Code`:
```go
_, err := grpcClient.Delete(ctx, &todopb.Todo{Task: "izpit"})
if status.Code(err) == codes.NotFound {
    fmt.Println("vnos ne obstaja:", status.Convert(err).Message())
}
```
Tak primer je tudi v odjemalcu v predlogi: v koraku 7 odjemalec ponovno izbriše vnos `vaje`, ki ga je izbrisal že v koraku 6, in preveri, da strežnik vrne napako s kodo `codes.NotFound`.
Funkcija `status.Code` vrne `codes.OK`, če napake ni, in `codes.Unknown`, če napaka ni napaka gRPC. Seznam vseh kod je na strani [gRPC Status Codes](https://grpc.io/docs/guides/status-codes/).


Celotna rešitev je v mapi [koda/resitev](./koda/resitev/).

## Preizkus

Strežnik in odjemalca poženemo v dveh ločenih terminalih. Najprej zaženemo strežnik (s stikalom `-p` lahko izberemo vrata, privzeto 9876):
```bash
$ go run ./cmd/server
gRPC server listening at moj-racunalnik:9876
```
Nato v drugem terminalu zaženemo odjemalca:

```bash
$ go run ./cmd/client -s localhost -p 9876
```
Pri zagonu odjemalca moramo za ime strežnika in vrata vpisati vrednosti, ki jih izpiše strežnik ob zagonu. Odjemalec izpiše:
```
gRPC client connecting to localhost:9876
1. Create: done
2. Read 1: [Task:"predavanja"] : done
3. Create: done
4. Read *: [Task:"predavanja" Task:"vaje"] : done
5. Update: done
6. Delete: done
7. Delete (neobstoječ zapis): not found : done
8. Create: done
9. Read *:
Task:"predavanja" Completed:true
Task:"domača naloga" Completed:true
done
```

Če poganjamo strežnik in odjemalca na gruči Arnes, oba ukaza izvedemo prek sistema SLURM z ukazom `srun`. Strežnik izpiše ime vozlišča, na katerem teče (npr. `wn101`), in to ime podamo odjemalcu.
```bash
$ srun go run ./cmd/server
$ srun go run ./cmd/client -s wn101 -p 9876
```

## Domača naloga 7

Vaša naloga je posodobiti storitev CRUD iz zgornjega primera tako, da bo nudila naročnino na dogodke v shrambi `TodoStorage`. Rešitev (modul) v obliki datoteke zip oddajte preko [spletne učilnice](https://ucilnica.fri.uni-lj.si/mod/assign/view.php?id=60917).

Odjemalcu želimo omogočiti spremljanje vseh dogodkov, ki se zgodijo v naši storitvi CRUD. Zato bomo specifikacijo programskega vmesnika razširili z naslednjimi vnosi:
```protobuf
message TodoEvent {
    Todo    T = 1;
    string  Action = 2;
}

service CRUD {
    //...
    rpc Subscribe(google.protobuf.Empty) returns (stream TodoEvent);
}
```
Sporočilo `TodoEvent` vsebuje vnos `T`, ki se je v shrambi spremenil, in vrsto izvedene akcije `Action` v obliki niza:
- `create`: Dodan nov vnos v shrambo.
- `update`: Posodobljen vnos v shrambi.
- `delete`: Izbrisan vnos.

Odjemalec se s pomočjo metode `Subscribe` naroči na dogodke in jih prejme v obliki sporočila `TodoEvent` od strežnika takoj, ko se zgodijo. Delovanje naročnine preverite tako, da znotraj odjemalca v ločeni gorutini zaženete več akcij, ki spreminjajo vsebino shrambe. Med posamezne klice vstavite kratek premor (1 sekundo). V drugi gorutini pa spremljajte zaporedje dogodkov s pomočjo metode `Subscribe` in jih izpisujte.

Pri tem upoštevajte še naslednje zahteve:
- Strežnik dogodek naročnikom pošlje samo ob uspešni spremembi shrambe. Ob neuspešni operaciji (npr. posodobitvi neobstoječega vnosa) dogodka ne pošlje.
- Odjemalec v testnem zaporedju namerno izvede vsaj eno neuspešno operacijo (npr. `Delete` neobstoječega vnosa) in izpiše prejeto kodo napake.
- Ko odjemalec konča z akcijami, naročnino prekine s preklicem konteksta. Strežnik to zazna (`stream.Context().Done()`), naročnika odstrani s seznama in vrne `status.FromContextError(ctx.Err()).Err()`.


**Namig:** odjemalec v predlogi za vse klice uporablja isti kontekst s časovno omejitvijo 1 s (`context.WithTimeout`). Ker naročnina traja dlje, bi tak kontekst potekel in klici bi vrnili napako `DeadlineExceeded`. Za klic `Subscribe` zato uporabite kontekst brez časovne omejitve (npr. `context.WithCancel`), ki ga prekličete, ko želite naročnino končati. Za ostale klice ob vsakem klicu ustvarite nov kontekst s časovno omejitvijo.

**Rok za oddajo 7. 12. 2026.**

