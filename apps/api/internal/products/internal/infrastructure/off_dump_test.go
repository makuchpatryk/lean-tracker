package infrastructure

import (
	"context"
	"strings"
	"testing"

	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

func TestEachReadsCountriesTags(t *testing.T) {
	// The --country filter of offsync relies on countries_tags being read from the dump.
	dump := `{"code":"5901234123457","product_name":"Skyr","countries_tags":["en:france","en:poland"]}
{"code":"3017620422003","product_name":"No countries"}
`
	var got []domain.OFFRecord
	err := each(context.Background(), strings.NewReader(dump), func(r domain.OFFRecord) error {
		got = append(got, r)
		return nil
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(got) != 2 || !got[0].InCountry("en:poland") || len(got[1].Countries) != 0 {
		t.Errorf("records = %+v", got)
	}
}
