package domain

import (
	"crypto/sha256"
	"fmt"
	"strings"
	"unicode/utf8"

	"example.com/lean-tracker/apps/api/internal/kernel/limits"
)

// OFFRecord is the part of one Open Food Facts dump record that FR-007 maps. A nil number means the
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

// CountryTag turns a country name as the operator types it ("Poland", "united states", "en:poland") into the
// tag Open Food Facts uses in countries_tags ("en:poland", "en:united-states"). It returns "" for a blank name.
func CountryTag(name string) string {
	name = strings.TrimPrefix(strings.ToLower(strings.TrimSpace(name)), "en:")
	name = strings.Join(strings.Fields(name), "-")
	if name == "" {
		return ""
	}
	return "en:" + name
}

// InCountry reports whether the record lists the country tag (see CountryTag) in its countries.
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
// incomplete: a missing name or kcal shows in Fields.Missing and goes to the gaps report.
//
// Values outside the limits of FR-008 count as missing, since OFF data is untrusted: a bad kcal makes
// the product incomplete, a bad protein, fat or carbs value becomes 0 like an absent one.
func MapOFF(r OFFRecord) (Fields, bool) {
	if !IsBarcode(r.Code) {
		return Fields{}, false
	}
	f := Fields{
		Name:        truncate(strings.TrimSpace(r.Name), limits.ProductNameMax),
		Brand:       truncate(firstBrand(r.Brands), limits.ProductBrandMax),
		Barcode:     r.Code,
		BaseUnit:    UnitGram,
		Kcal:        withinRange(r.Kcal, limits.ProductKcalMin, limits.ProductKcalMax),
		Protein:     zeroIfMissing(r.Protein, limits.ProductMacroMin, limits.ProductMacroMax),
		Fat:         zeroIfMissing(r.Fat, limits.ProductMacroMin, limits.ProductMacroMax),
		Carbs:       zeroIfMissing(r.Carbs, limits.ProductMacroMin, limits.ProductMacroMax),
		ServingSize: withinRange(r.ServingQuantity, limits.ServingSizeMin, limits.ServingSizeMax),
	}
	if u := strings.ToLower(strings.TrimSpace(r.QuantityUnit)); u == "ml" || u == "l" {
		f.BaseUnit = UnitMillilitre
	}
	return f, true
}

// MergeOFF returns current updated with the OFF fields in incoming, except the fields in manual: an
// author's fix is never overwritten by a later sync (per field, not per product). The barcode is the
// product's key and never changes.
func MergeOFF(current, incoming Fields, manual []Field) Fields {
	skip := make(map[Field]bool, len(manual))
	for _, f := range manual {
		skip[f] = true
	}
	merged := incoming
	merged.Barcode = current.Barcode
	if skip[FieldName] {
		merged.Name = current.Name
	}
	if skip[FieldBrand] {
		merged.Brand = current.Brand
	}
	if skip[FieldBaseUnit] {
		merged.BaseUnit = current.BaseUnit
	}
	if skip[FieldKcal] {
		merged.Kcal = current.Kcal
	}
	if skip[FieldProtein] {
		merged.Protein = current.Protein
	}
	if skip[FieldFat] {
		merged.Fat = current.Fat
	}
	if skip[FieldCarbs] {
		merged.Carbs = current.Carbs
	}
	if skip[FieldServingSize] {
		merged.ServingSize = current.ServingSize
	}
	return merged
}

// OFFID is the stable id of the OFF product with that barcode, a UUID derived from the barcode, so a
// repeated sync updates the same row and a product that returns to OFF revives its old row.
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
