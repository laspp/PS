// Paket todopb vsebuje sporočila in storitev gRPC za shrambo nalog.
// Datoteki todo.pb.go in todo_grpc.pb.go ustvari prevajalnik protoc iz datoteke todo.proto.
package todopb

//go:generate protoc --go_out=. --go_opt=paths=source_relative --go-grpc_out=. --go-grpc_opt=paths=source_relative todo.proto
