// Package limits holds the rule values the API enforces. Each value is mirrored in
// apps/mobile/lib/kernel/limits and held equal to apps/api/openapi.yaml by a test (ARCHITECTURE AD6).
package limits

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
