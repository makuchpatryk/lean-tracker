// Package sync is the public entry of the sync module: the generic push/pull protocol of FR-013
// (POST /v1/sync/push, GET /v1/sync/pull, GET /v1/sync/entries). It knows no feature module. A module
// that owns syncable rows implements Store (and, for diary entries, EntryHistory) and cmd/api passes
// the stores in (ARCHITECTURE AD4, AD11).
package sync

import (
	"example.com/lean-tracker/apps/api/internal/kernel/clock"
	"example.com/lean-tracker/apps/api/internal/sync/internal/application"
	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
	"example.com/lean-tracker/apps/api/internal/sync/internal/infrastructure"
	"example.com/lean-tracker/apps/api/internal/sync/internal/transport"
)

// Collection names a synced collection as the contract does.
type Collection = domain.Collection

// Synced collections.
const (
	Entries   = domain.Entries
	Products  = domain.Products
	Favorites = domain.Favorites
	Recents   = domain.Recents
	Meals     = domain.Meals
	Settings  = domain.Settings
)

// SettingsKey is the key of the one settings record of a user.
const SettingsKey = domain.SettingsKey

// Record is one synced row: key, conflict timestamp, tombstone and the contract JSON.
type Record = domain.Record

// Change is a stored record with the server sequence it was written at.
type Change = domain.Change

// Store is the port a collection owner implements to make its rows sync.
type Store = domain.Store

// AfterPusher is the optional hook a Store implements to run once after a push batch.
type AfterPusher = domain.AfterPusher

// Counter is the optional hook a Store implements to count the rows of a user, deleted rows included; push
// holds the per-user cap of each collection with it.
type Counter = domain.Counter

// RateLimiter is the port cmd/api fills with a shared counter (Redis); push is limited per user with it.
type RateLimiter = domain.RateLimiter

// EntryHistory is the port the diary implements for date-range reads of its entries.
type EntryHistory = domain.EntryHistory

// EntryPage is a page of diary entries of a date range.
type EntryPage = domain.EntryPage

// Querier is the database handle a store runs its SQL on; it belongs to the transaction sync opened.
type Querier = domain.Querier

// Row is one result row of a Querier.
type Row = domain.Row

// Rows is a result set of a Querier.
type Rows = domain.Rows

// Rejection is the error a Store returns for a record it refuses; the rest of the batch goes on.
type Rejection = domain.Rejection

// RejectionCode is the reason of a Rejection, named as in the contract.
type RejectionCode = domain.RejectionCode

// Rejection codes of the contract's SyncRejectionCode.
const (
	CodeValidation       = domain.CodeValidation
	CodeDuplicateBarcode = domain.CodeDuplicateBarcode
	CodeForbidden        = domain.CodeForbidden
)

// Reject returns the error a Store gives for a record it refuses.
func Reject(code RejectionCode, reason string) error { return domain.Reject(code, reason) }

// ErrAccountGone is what a sync request answers when the user in the token no longer exists in Auth.
var ErrAccountGone = domain.ErrAccountGone

// ErrInvalidRequest is what an EntryHistory returns for a malformed keyset.
var ErrInvalidRequest = domain.ErrInvalidRequest

// Handler implements the sync routes of the generated strict server.
type Handler = transport.Handler

// Pool is what the module needs from the database: transactions. *pgxpool.Pool satisfies it.
type Pool = infrastructure.Pool

// New builds the module from a database pool, a clock and the stores of the collection owners. The
// module builds its own Postgres adapter because Go's internal/ rule hides sync/internal/infrastructure
// from cmd/api, which stays the composition root: it creates the pool and the clock, builds each
// owner's store and passes them in (ARCHITECTURE AD4, AD11). The stores must include one that
// implements EntryHistory (the diary's); history is the one that serves /v1/sync/entries. The limiter
// counts the pushes of each user (SEC1).
func New(pool Pool, clk clock.Clock, limiter RateLimiter, history EntryHistory, stores ...Store) *Handler {
	uow := infrastructure.NewUnitOfWork(pool)
	users := infrastructure.NewUsers()
	return transport.NewHandler(
		application.NewThrottledPush(application.NewPush(uow, clk, users, stores), limiter),
		application.NewPull(uow, users, stores),
		application.NewEntries(uow, users, history),
	)
}

// DB is a pgx pool or transaction.
type DB = infrastructure.PgxDB

// NewQuerier wraps a pgx pool or transaction as the Querier a Store takes. cmd/api needs none (sync
// opens the transactions itself); the store tests of the collection owners use it.
func NewQuerier(db DB) Querier { return infrastructure.NewQuerier(db) }
