// Package limits holds the rule values the API enforces. Each value is held equal to apps/api/openapi.yaml by a
// test, and the ones the app needs too are mirrored in apps/mobile/lib/kernel/limits (ARCHITECTURE AD6).
package limits

import "time"

// Daily goal ranges (BR-003): kcal is an integer from 500 to 10000; protein, fat and carbs are
// integers from 0 to 1000 grams.
const (
	GoalKcalMin  = 500
	GoalKcalMax  = 10000
	GoalMacroMin = 0
	GoalMacroMax = 1000
)

// Product field limits (FR-008): name 1-120 and brand up to 80 characters, barcode 8-13 digits,
// kcal 0-9999, protein, fat and carbs 0-100 per 100 g/ml, serving size 0.1-10000.
const (
	ProductNameMin    = 1
	ProductNameMax    = 120
	ProductBrandMax   = 80
	BarcodeMin        = 8
	BarcodeMax        = 13
	ProductKcalMin    = 0
	ProductKcalMax    = 9999
	ProductMacroMin   = 0
	ProductMacroMax   = 100
	ServingSizeMin    = 0.1
	ServingSizeMax    = 10000
	SearchQueryMin    = 2
	SearchQueryMax    = 30
	SearchResultLimit = 30
)

// Diary entry (BR-003, FR-004): quantity 0.1-10000 with at most one decimal, source_ref up to 64
// characters. The snapshot of an entry uses the product limits above.
const (
	QuantityMin      = 0.1
	QuantityMax      = 10000
	QuantityDecimals = 1
	SourceRefMax     = 64
)

// Sync (FR-013): at most 500 records in one push and 500 on one pull page or entries page.
const (
	SyncPushMax = 500
	SyncPageMax = 500
	// SyncPushBodyMaxBytes caps the body of POST /v1/sync/push at 1 MB.
	SyncPushBodyMaxBytes = 1 << 20
)

// Per-user caps on sync (SEC1): the rows one user may hold, deleted rows (tombstones) counted, and the pushes
// one user may send in a minute. Held equal to x-user-limits of the SyncPush schema.
const (
	SyncEntriesMax     = 10000
	SyncOwnProductsMax = 2000
	SyncFavoritesMax   = 2000
	SyncMealsMax       = 100
	SyncPushPerMinute  = 20
)

// Meals (BR-005, FR-013): a meal id is 1-64 characters, a name 1-40, a position 0-999. The app keeps 1 to 10
// live meals; the server does not count them.
const (
	MealIDMin       = 1
	MealIDMax       = 64
	MealNameMin     = 1
	MealNameMax     = 40
	MealPositionMin = 0
	MealPositionMax = 999
)

// Favorites and recents (FR-009, FR-010): a product key is off:{barcode} or own:{id}, 5-80 characters;
// the API keeps the 20 newest recents per user.
const (
	ProductKeyMin = 5
	ProductKeyMax = 80
	RecentsKeep   = 20
)

// Password sign-in attempts in one window, every attempt counted (task 17). Held equal to x-login-limits of the
// AuthSignIn schema.
const (
	LoginAttemptsPerAccount = 10
	LoginAttemptsPerIP      = 50
	LoginWindow             = 15 * time.Minute
)

// PKCEStateTTL is how long a started sign-in link can be exchanged for a session.
const PKCEStateTTL = 10 * time.Minute

// Fields of the public auth routes, held equal to the Auth* schemas. The shortest password is a setting of the
// auth provider, not of this API.
const (
	EmailMin        = 3
	EmailMax        = 254
	PasswordMin     = 1
	PasswordMax     = 72
	DeviceKeyMin    = 32
	DeviceKeyMax    = 128
	AuthCodeMax     = 512
	AuthStateMax    = 128
	RefreshTokenMax = 4096
	// AuthBodyMaxBytes caps the body of the auth routes: they are public, so nobody may send a large one.
	AuthBodyMaxBytes = 16 << 10
)
