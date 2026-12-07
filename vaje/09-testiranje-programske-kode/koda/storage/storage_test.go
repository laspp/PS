package storage

import (
	"errors"
	"fmt"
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
