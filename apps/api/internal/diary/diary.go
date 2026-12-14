// Package diary is the public entry of the diary module on the API: the sync stores of diary entries and
// of the meals of a user (FR-004, BR-005, FR-013). Entries reach the server only through sync, so the module has no routes of its own.
package diary

import "example.com/lean-tracker/apps/api/internal/diary/internal/infrastructure"

// SyncStore stores diary entries for sync. It implements sync.Store and sync.EntryHistory.
type SyncStore = infrastructure.EntriesStore

// NewSyncStore builds the store. It needs no database handle: sync passes the Querier of its own
// transaction to every call, which is what makes the writes of one push atomic (ARCHITECTURE AD11).
func NewSyncStore() *SyncStore { return infrastructure.NewEntriesStore() }

// MealsStore stores the meals of a user for sync. It implements sync.Store.
type MealsStore = infrastructure.MealsStore

// NewMealsStore builds the meals store; like NewSyncStore it needs no database handle.
func NewMealsStore() *MealsStore { return infrastructure.NewMealsStore() }
