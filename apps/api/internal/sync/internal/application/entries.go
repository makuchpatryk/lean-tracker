package application

import (
	"context"
	"fmt"
	"time"

	"example.com/lean-tracker/apps/api/internal/kernel/limits"
	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
)

// Entries returns the diary entries of a date range, for history older than the first pull and for
// days not yet on the device.
type Entries struct {
	uow     UnitOfWork
	users   domain.Users
	history domain.EntryHistory
}

// NewEntries returns the use case reading through uow from the diary's history port. users tells
// whether the caller still exists.
func NewEntries(uow UnitOfWork, users domain.Users, history domain.EntryHistory) *Entries {
	return &Entries{uow: uow, users: users, history: history}
}

// Execute returns one page of at most limits.SyncPageMax entries dated from..to, newest first, after
// the keyset when given. A range that ends before it starts is domain.ErrInvalidRequest.
func (e *Entries) Execute(ctx context.Context, userID string, from, to time.Time, after string) (domain.EntryPage, error) {
	if to.Before(from) {
		return domain.EntryPage{}, fmt.Errorf("%w: to is before from", domain.ErrInvalidRequest)
	}
	var page domain.EntryPage
	err := e.uow.Read(ctx, func(q domain.Querier) error {
		if err := requireUser(ctx, e.users, q, userID); err != nil {
			return err
		}
		var err error
		page, err = e.history.EntriesInRange(ctx, q, userID, from, to, after, limits.SyncPageMax)
		return err
	})
	return page, err
}
