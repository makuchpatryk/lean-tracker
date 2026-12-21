package application_test

import (
	"context"
	"encoding/json"
	"errors"
	"sort"
	"time"

	"example.com/lean-tracker/apps/api/internal/sync/internal/application"
	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
)

type fixedClock struct{ now time.Time }

func (c fixedClock) Now() time.Time { return c.now }

var now = time.Date(2026, 12, 10, 12, 0, 0, 0, time.UTC)

// fakeStore is an in-memory domain.Store. Its records are JSON {"key","at","deleted","note"}; a record
// whose note is "invalid" is refused at decode, one whose note is "duplicate" or "forbidden" is refused
// by Put. The rows are per user and every Put takes the next server sequence, like the real stores.
type fakeStore struct {
	collection domain.Collection
	rows       map[string]map[string]fakeRow // user -> key -> row
	seq        *int64
	puts       []domain.Record
	storedCall int
	afterPush  int
	putErr     error
	lastFrom   *time.Time
	countCalls int
	countErr   error
}

type fakeRow struct {
	rec domain.Record
	seq int64
}

func newFakeStore(c domain.Collection, seq *int64) *fakeStore {
	return &fakeStore{collection: c, rows: map[string]map[string]fakeRow{}, seq: seq}
}

type fakeWire struct {
	Key     string     `json:"key"`
	At      time.Time  `json:"at"`
	Deleted *time.Time `json:"deleted,omitempty"`
	Note    string     `json:"note,omitempty"`
}

func payload(key string, at time.Time, note string) json.RawMessage {
	b, _ := json.Marshal(fakeWire{Key: key, At: at, Note: note})
	return b
}

func tombstone(key string, at time.Time) json.RawMessage {
	b, _ := json.Marshal(fakeWire{Key: key, At: at, Deleted: &at})
	return b
}

func (s *fakeStore) Collection() domain.Collection { return s.collection }

func (s *fakeStore) Decode(p json.RawMessage) (domain.Record, error) {
	var w fakeWire
	if err := json.Unmarshal(p, &w); err != nil {
		return domain.Record{}, domain.Reject(domain.CodeValidation, "bad json")
	}
	rec := domain.Record{Key: w.Key, UpdatedAt: w.At, DeletedAt: w.Deleted, Payload: p}
	if w.Note == "invalid" {
		return rec, domain.Reject(domain.CodeValidation, "invalid")
	}
	return rec, nil
}

func (s *fakeStore) user(u string) map[string]fakeRow {
	if s.rows[u] == nil {
		s.rows[u] = map[string]fakeRow{}
	}
	return s.rows[u]
}

func (s *fakeStore) seed(user string, key string, at time.Time) {
	*s.seq++
	s.user(user)[key] = fakeRow{rec: domain.Record{Key: key, UpdatedAt: at, Payload: payload(key, at, "")}, seq: *s.seq}
}

func (s *fakeStore) Stored(_ context.Context, _ domain.Querier, user string, keys []string) (map[string]domain.Record, error) {
	s.storedCall++
	out := map[string]domain.Record{}
	for _, k := range keys {
		if row, ok := s.user(user)[k]; ok {
			out[k] = row.rec
		}
	}
	return out, nil
}

// Count is the number of rows of the user, tombstones included, like the real stores.
func (s *fakeStore) Count(_ context.Context, _ domain.Querier, user string) (int, error) {
	s.countCalls++
	return len(s.user(user)), s.countErr
}

func (s *fakeStore) Put(_ context.Context, _ domain.Querier, user string, rec domain.Record) error {
	if s.putErr != nil {
		return s.putErr
	}
	var w fakeWire
	_ = json.Unmarshal(rec.Payload, &w)
	switch w.Note {
	case "duplicate":
		return domain.Reject(domain.CodeDuplicateBarcode, "dup")
	case "forbidden":
		return domain.Reject(domain.CodeForbidden, "not yours")
	}
	s.puts = append(s.puts, rec)
	*s.seq++
	// The stored payload carries the stamp the server wrote, like a row read back from the table.
	rec.Payload = payload(rec.Key, rec.UpdatedAt, w.Note)
	s.user(user)[rec.Key] = fakeRow{rec: rec, seq: *s.seq}
	return nil
}

func (s *fakeStore) Changes(_ context.Context, _ domain.Querier, user string, after int64, limit int, from *time.Time) ([]domain.Change, error) {
	s.lastFrom = from
	var out []domain.Change
	for _, row := range s.user(user) {
		if row.seq > after {
			out = append(out, domain.Change{Seq: row.seq, Record: row.rec})
		}
	}
	sort.Slice(out, func(i, j int) bool { return out[i].Seq < out[j].Seq })
	if len(out) > limit {
		out = out[:limit]
	}
	return out, nil
}

// afterPushStore adds the optional AfterPush hook.
type afterPushStore struct{ *fakeStore }

func (s *afterPushStore) AfterPush(context.Context, domain.Querier, string) error {
	s.afterPush++
	return nil
}

// fakeUOW runs the functions directly. A savepoint that fails restores the rows as they were, and a
// write that fails restores everything, so tests see the effect of rollbacks.
type fakeUOW struct {
	stores    []*fakeStore
	writes    int
	reads     int
	committed bool
	lockedFor string
}

type fakeTx struct{ u *fakeUOW }

func (fakeTx) Exec(context.Context, string, ...any) (int64, error) { return 0, nil }
func (fakeTx) Query(context.Context, string, ...any) (domain.Rows, error) {
	return nil, errors.New("not used")
}
func (fakeTx) QueryRow(context.Context, string, ...any) domain.Row { return nil }

func (t fakeTx) Savepoint(_ context.Context, fn func(domain.Querier) error) error {
	saved := t.u.snapshot()
	if err := fn(t); err != nil {
		t.u.restore(saved)
		return err
	}
	return nil
}

type rowsSnapshot []map[string]map[string]fakeRow

func (u *fakeUOW) snapshot() rowsSnapshot {
	var snap rowsSnapshot
	for _, s := range u.stores {
		copyRows := map[string]map[string]fakeRow{}
		for user, rows := range s.rows {
			copyRows[user] = map[string]fakeRow{}
			for k, v := range rows {
				copyRows[user][k] = v
			}
		}
		snap = append(snap, copyRows)
	}
	return snap
}

func (u *fakeUOW) restore(snap rowsSnapshot) {
	for i, s := range u.stores {
		s.rows = snap[i]
	}
}

func (u *fakeUOW) Write(_ context.Context, userID string, fn func(application.Tx) error) error {
	u.writes++
	u.lockedFor = userID
	saved := u.snapshot()
	if err := fn(fakeTx{u: u}); err != nil {
		u.restore(saved)
		return err
	}
	u.committed = true
	return nil
}

func (u *fakeUOW) Read(_ context.Context, fn func(domain.Querier) error) error {
	u.reads++
	return fn(fakeTx{u: u})
}

// fakeUsers is a domain.Users where every user exists unless listed in gone.
type fakeUsers struct {
	gone  map[string]bool
	err   error
	calls int
}

func (f *fakeUsers) Exists(_ context.Context, _ domain.Querier, userID string) (bool, error) {
	f.calls++
	return !f.gone[userID], f.err
}
