// Package settings is the public entry of the settings module on the API: the sync store of the daily
// goals of a user (BR-003, FR-013). Goals reach the server only through sync, so the module has no
// routes of its own.
package settings

import "example.com/lean-tracker/apps/api/internal/settings/internal/infrastructure"

// SyncStore stores the goals of a user for sync. It implements sync.Store.
type SyncStore = infrastructure.GoalsStore

// NewSyncStore builds the store. It needs no database handle: sync passes the Querier of its own
// transaction to every call, which is what makes the writes of one push atomic (ARCHITECTURE AD11).
func NewSyncStore() *SyncStore { return infrastructure.NewGoalsStore() }
