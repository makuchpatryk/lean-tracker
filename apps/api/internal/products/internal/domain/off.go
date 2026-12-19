package domain

import (
	"crypto/sha256"
	"fmt"
	"math"
	"sort"
	"strings"
	"time"
	"unicode/utf8"

	"example.com/lean-tracker/apps/api/internal/kernel/limits"
)

// PolandTag is the countries_tags value of Poland: products sold there come first in a search (Q18).
const PolandTag = "en:poland"

// valueDecimals is the precision of the values the API returns for an OFF product: the scale of the
// numeric(…,1) columns that store the snapshot of a diary entry, so an entry has the same values on
// every device after sync.
const valueDecimals = 1

// OFFRecord is the part of one live Open Food Facts record that FR-007 maps. A nil number means the
// record does not carry it.
type OFFRecord struct {
	Code            string
	Name            string // product_name
	Brands          string // brands: comma separated
	QuantityUnit    string // product_quantity_unit
	Kcal            *float64
	Protein         *float64
	Fat             *float64
	Carbs           *float64
	ServingQuantity *float64
	Countries       []string // countries_tags, e.g. "en:poland"
}

// InCountry reports whether the record lists the country tag (for example PolandTag) in its countries.
func (r OFFRecord) InCountry(tag string) bool {
	for _, c := range r.Countries {
		if c == tag {
			return true
		}
	}
	return false
}

// MapOFF maps an OFF record to product fields (FR-007). ok is false when the record has no usable
// barcode, because the barcode is the product's key. Otherwise the fields come back even when
// incomplete: a missing name or kcal shows in Fields.Missing.
//
// Values are rounded to valueDecimals first, then checked against the limits of FR-008, so the range is
// tested on the number the API returns. Values outside the limits count as missing, since OFF data is
// untrusted: a bad kcal makes the product incomplete, a bad protein, fat or carbs value becomes 0 like
// an absent one.
func MapOFF(r OFFRecord) (Fields, bool) {
	if !IsBarcode(r.Code) {
		return Fields{}, false
	}
	f := Fields{
		Name:        truncate(strings.TrimSpace(r.Name), limits.ProductNameMax),
		Brand:       truncate(firstBrand(r.Brands), limits.ProductBrandMax),
		Barcode:     r.Code,
		BaseUnit:    UnitGram,
		Kcal:        withinRange(rounded(r.Kcal), limits.ProductKcalMin, limits.ProductKcalMax),
		Protein:     zeroIfMissing(rounded(r.Protein), limits.ProductMacroMin, limits.ProductMacroMax),
		Fat:         zeroIfMissing(rounded(r.Fat), limits.ProductMacroMin, limits.ProductMacroMax),
		Carbs:       zeroIfMissing(rounded(r.Carbs), limits.ProductMacroMin, limits.ProductMacroMax),
		ServingSize: withinRange(rounded(r.ServingQuantity), limits.ServingSizeMin, limits.ServingSizeMax),
	}
	if u := strings.ToLower(strings.TrimSpace(r.QuantityUnit)); u == "ml" || u == "l" {
		f.BaseUnit = UnitMillilitre
	}
	return f, true
}

// OFFProduct turns a live OFF record into a product stamped with the time of the lookup. ok is false when
// the record has no usable barcode or lacks a name or kcal: such a record is dropped, like the incomplete
// products of the old import were hidden (FR-007).
func OFFProduct(r OFFRecord, at time.Time) (Product, bool) {
	f, ok := MapOFF(r)
	if !ok || !f.Complete() {
		return Product{}, false
	}
	return Product{ID: OFFID(r.Code), Source: SourceOff, Fields: f, UpdatedAt: at}, true
}

// OrderOFF returns the records with the ones sold in Poland first. The sort is stable, so Open Food Facts'
// own relevance order holds inside each group (Q18).
func OrderOFF(records []OFFRecord) []OFFRecord {
	ordered := append([]OFFRecord(nil), records...)
	sort.SliceStable(ordered, func(i, j int) bool {
		return ordered[i].InCountry(PolandTag) && !ordered[j].InCountry(PolandTag)
	})
	return ordered
}

// OFFID is the stable id of the OFF product with that barcode, a UUID derived from the barcode, so the
// phone's cache, favorites and recents agree on one id for it.
func OFFID(barcode string) string {
	sum := sha256.Sum256([]byte("lean-tracker/off/" + barcode))
	sum[6] = sum[6]&0x0f | 0x50 // version 5 layout
	sum[8] = sum[8]&0x3f | 0x80 // RFC 4122 variant
	return fmt.Sprintf("%x-%x-%x-%x-%x", sum[0:4], sum[4:6], sum[6:8], sum[8:10], sum[10:16])
}

func firstBrand(brands string) string {
	first, _, _ := strings.Cut(brands, ",")
	return strings.TrimSpace(first)
}

func truncate(s string, maxRunes int) string {
	if utf8.RuneCountInString(s) <= maxRunes {
		return s
	}
	return string([]rune(s)[:maxRunes])
}

// rounded returns v rounded half away from zero to valueDecimals decimals, like Postgres numeric; nil
// stays nil. A NaN or infinite value is never passed in: the OFF client reads it as missing.
func rounded(v *float64) *float64 {
	if v == nil {
		return nil
	}
	scale := math.Pow(10, valueDecimals)
	r := math.Round(*v*scale) / scale
	if r == 0 {
		r = 0 // a small negative value rounds to -0, which would print as "-0"
	}
	return &r
}

func withinRange(v *float64, lo, hi float64) *float64 {
	if v == nil || !inRange(*v, lo, hi) {
		return nil
	}
	return v
}

func zeroIfMissing(v *float64, lo, hi float64) float64 {
	if v = withinRange(v, lo, hi); v == nil {
		return 0
	}
	return *v
}
