// Package domain holds the sync rules: the generic record, the last-writer-wins decision, clamping of
// a phone's clock and the classification of a push result (FR-013). It also declares the ports the
// collection owners implement; it knows nothing about Postgres, HTTP or any module.
package domain

import (
	"encoding/json"
	"time"
)

// Collection names a synced collection as the contract spells it in SyncCollection.
type Collection string

// Synced collections, in the order a push processes them.
const (
	Entries   Collection = "entries"
	Products  Collection = "products"
	Favorites Collection = "favorites"
	Recents   Collection = "recents"
	Meals     Collection = "meals"
	Settings  Collection = "settings"
)

// Record is one synced row as sync sees it: the key that identifies it inside its collection, the
// timestamp that decides conflicts, the tombstone and the contract JSON of the row. Only the owner of
// the collection knows the payload; sync never reads it.
//
// Key is the id for entries, meals and own products, the product_key for favorites and recents, and
// SettingsKey for the goals. UpdatedAt is last_used_at for recents.
type Record struct {
	Key       string
	UpdatedAt time.Time
	DeletedAt *time.Time
	Payload   json.RawMessage
}

// SettingsKey is the key of the one settings record of a user.
const SettingsKey = "settings"

// Change is a stored record together with the server sequence it was last written at.
type Change struct {
	Seq    int64
	Record Record
}
