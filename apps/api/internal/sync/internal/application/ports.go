// Package application holds the sync use cases: Push, Pull and Entries. Each is one intent of the phone;
// the collections are reached only through the Store ports of the owners (ARCHITECTURE AD4).
package application

import (
	"context"

	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
)

// Tx is the open transaction of a push: a Querier plus savepoints, so one refused record rolls back
// only its own writes.
type Tx interface {
	domain.Querier
	// Savepoint runs fn in a nested transaction. When fn returns an error the nested transaction is
	// rolled back and the error returned; otherwise it is released.
	Savepoint(ctx context.Context, fn func(domain.Querier) error) error
}

// UnitOfWork opens the transactions of the use cases.
type UnitOfWork interface {
	// Write runs fn in one transaction that holds the advisory lock of userID, so pushes of one user
	// run one after another and server_seq grows in commit order. It commits when fn returns nil and
	// rolls back otherwise.
	Write(ctx context.Context, userID string, fn func(Tx) error) error
	// Read runs fn on one consistent snapshot (read only), so a pull sees a push entirely or not at all.
	Read(ctx context.Context, fn func(domain.Querier) error) error
}
