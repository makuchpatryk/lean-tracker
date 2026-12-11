package domain

import (
	"context"
	"encoding/json"
	"time"
)

// Row is one result row.
type Row interface {
	Scan(dest ...any) error
}

// Rows is a result set; it is closed by its reader.
type Rows interface {
	Next() bool
	Scan(dest ...any) error
	Err() error
	Close()
}

// Querier is the database handle of a store call: the open transaction of a push or the snapshot of a
// pull. Statements use $n parameters only. The stores of the collection owners run their SQL on it,
// so they join the transaction sync opened.
type Querier interface {
	// Exec runs a statement and returns the number of rows it changed.
	Exec(ctx context.Context, sql string, args ...any) (int64, error)
	Query(ctx context.Context, sql string, args ...any) (Rows, error)
	QueryRow(ctx context.Context, sql string, args ...any) Row
}

// Store is the port a collection owner implements so that its rows sync. The owner decodes and
// validates its own payload; sync only moves records and decides conflicts (AD4).
type Store interface {
	// Collection names the collection in the contract.
	Collection() Collection
	// Decode parses and validates one contract record. A record it refuses comes back as a *Rejection;
	// when the key could be read the returned Record still carries it, so the answer can name it.
	Decode(payload json.RawMessage) (Record, error)
	// Stored returns the records of userID with these keys, by key, in contract JSON. It never returns a
	// row of another user.
	Stored(ctx context.Context, q Querier, userID string, keys []string) (map[string]Record, error)
	// Put writes a record that won the conflict, stamping server_seq from the sequence. It returns a
	// *Rejection for a record it refuses (another user's id, a duplicate barcode).
	Put(ctx context.Context, q Querier, userID string, rec Record) error
	// Changes returns at most limit records of userID written after afterSeq, in server_seq order.
	// entriesFrom limits diary entries to that date and later; other stores ignore it.
	Changes(ctx context.Context, q Querier, userID string, afterSeq int64, limit int, entriesFrom *time.Time) ([]Change, error)
}

// AfterPusher is an optional part of a Store: it runs once in the push transaction after the batch has
// been written (recents trim themselves to the 20 newest).
type AfterPusher interface {
	AfterPush(ctx context.Context, q Querier, userID string) error
}

// EntryPage is a page of diary entries of a date range, newest first.
type EntryPage struct {
	Items []Record
	// NextAfter is the keyset of the page's last entry; empty when the range has no more.
	NextAfter string
	// HasOlder says that entries dated before the range start exist.
	HasOlder bool
}

// EntryHistory is the port the diary implements for the entries of a date range (older history and
// days not yet on the device). A malformed keyset returns ErrInvalidRequest.
type EntryHistory interface {
	EntriesInRange(ctx context.Context, q Querier, userID string, from, to time.Time, after string, limit int) (EntryPage, error)
}

// Users tells whether a user still exists in Auth. Every sync request asks first, so a phone of a
// deleted account learns it at its next contact with the server (FR-016).
type Users interface {
	// Exists reports whether userID is a user, on the snapshot or transaction of q.
	Exists(ctx context.Context, q Querier, userID string) (bool, error)
}
