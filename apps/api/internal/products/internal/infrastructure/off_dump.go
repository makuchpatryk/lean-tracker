package infrastructure

import (
	"bufio"
	"compress/gzip"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"math"
	"os"
	"strconv"
	"strings"

	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

// DumpFile reads an Open Food Facts JSONL dump (one JSON product per line), plain or gzipped by the
// .gz extension. It streams: only one line is in memory at a time.
type DumpFile struct{ path string }

// NewDumpFile returns a source reading the dump at path.
func NewDumpFile(path string) *DumpFile { return &DumpFile{path: path} }

// offLine is the part of a dump line that FR-007 maps. OFF writes numbers as numbers or as strings.
type offLine struct {
	Code            string    `json:"code"`
	Name            string    `json:"product_name"`
	Brands          string    `json:"brands"`
	QuantityUnit    string    `json:"product_quantity_unit"`
	ServingQuantity flexFloat `json:"serving_quantity"`
	Countries       []string  `json:"countries_tags"`
	Nutriments      struct {
		Kcal    flexFloat `json:"energy-kcal_100g"`
		Protein flexFloat `json:"proteins_100g"`
		Fat     flexFloat `json:"fat_100g"`
		Carbs   flexFloat `json:"carbohydrates_100g"`
	} `json:"nutriments"`
}

func (l offLine) record() domain.OFFRecord {
	return domain.OFFRecord{
		Code: l.Code, Name: l.Name, Brands: l.Brands, QuantityUnit: l.QuantityUnit,
		Kcal: l.Nutriments.Kcal.v, Protein: l.Nutriments.Protein.v, Fat: l.Nutriments.Fat.v,
		Carbs: l.Nutriments.Carbs.v, ServingQuantity: l.ServingQuantity.v, Countries: l.Countries,
	}
}

// Each calls fn for every well-formed line. A line that is not valid JSON is skipped (counted and
// logged once at the end), so one bad record does not abort a multi-million-line import.
func (d *DumpFile) Each(ctx context.Context, fn func(domain.OFFRecord) error) error {
	file, err := os.Open(d.path) // #nosec G304 -- the path is the operator's own CLI argument
	if err != nil {
		return fmt.Errorf("open dump: %w", err)
	}
	defer func() { _ = file.Close() }()
	var src io.Reader = file
	if strings.HasSuffix(d.path, ".gz") {
		gz, err := gzip.NewReader(file)
		if err != nil {
			return fmt.Errorf("read dump: %w", err)
		}
		defer func() { _ = gz.Close() }()
		src = gz
	}
	return each(ctx, src, fn)
}

func each(ctx context.Context, src io.Reader, fn func(domain.OFFRecord) error) error {
	reader := bufio.NewReaderSize(src, 1<<20)
	var malformed int
	for {
		if err := ctx.Err(); err != nil {
			return err
		}
		line, readErr := reader.ReadBytes('\n')
		if len(strings.TrimSpace(string(line))) > 0 {
			var parsed offLine
			if err := json.Unmarshal(line, &parsed); err != nil {
				malformed++
			} else if err := fn(parsed.record()); err != nil {
				return err
			}
		}
		if errors.Is(readErr, io.EOF) {
			break
		}
		if readErr != nil {
			return fmt.Errorf("read dump: %w", readErr)
		}
	}
	if malformed > 0 {
		slog.Warn("products: dump lines skipped as malformed", "lines", malformed)
	}
	return nil
}

// flexFloat reads a JSON number, a numeric string or null; anything else is "missing".
type flexFloat struct{ v *float64 }

func (f *flexFloat) UnmarshalJSON(b []byte) error {
	f.v = nil
	s := strings.TrimSpace(strings.Trim(strings.TrimSpace(string(b)), `"`))
	if s == "" || s == "null" {
		return nil
	}
	n, err := strconv.ParseFloat(s, 64)
	if err != nil || math.IsNaN(n) || math.IsInf(n, 0) {
		return nil
	}
	f.v = &n
	return nil
}
