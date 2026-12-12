package main

import (
	"encoding/csv"
	"errors"
	"flag"
	"fmt"
	"io"
	"strings"

	"example.com/lean-tracker/apps/api/internal/products"
)

const usage = `usage:
  offsync [--country <name>] <dump.jsonl[.gz]>  import an Open Food Facts dump; --country keeps only products listing
                                                that OFF country (e.g. poland); products without a country are dropped
  offsync --report [--out gaps.csv]             write products without name or kcal as CSV
  offsync --fix <barcode> --<field> <value>     set one field (one of: %s)
`

const defaultReportPath = "offsync-gaps.csv"

type mode int

const (
	modeSync mode = iota + 1
	modeReport
	modeFix
)

// command is a parsed command line.
type command struct {
	mode       mode
	dumpPath   string // modeSync
	country    string // modeSync: OFF country name, empty = every country
	reportPath string // modeReport
	barcode    string // modeFix
	field      string // modeFix: one of products.FixableFields
	value      string // modeFix
}

// parseArgs reads the command line (without the program name): exactly one mode, and for --fix exactly
// one field flag.
func parseArgs(args []string) (command, error) {
	fs := flag.NewFlagSet("offsync", flag.ContinueOnError)
	fs.SetOutput(io.Discard)
	report := fs.Bool("report", false, "write the gaps CSV")
	out := fs.String("out", defaultReportPath, "CSV file for --report")
	country := fs.String("country", "", "import only products of this OFF country")
	barcode := fs.String("fix", "", "barcode to fix")
	fieldFlags := map[string]*string{}
	for _, name := range products.FixableFields() {
		fieldFlags[name] = fs.String(name, "", "new value of "+name)
	}
	if err := fs.Parse(args); err != nil {
		return command{}, err
	}
	set := map[string]bool{}
	fs.Visit(func(f *flag.Flag) { set[f.Name] = true })

	var chosen []string // the field flags that were given
	for _, name := range products.FixableFields() {
		if set[name] {
			chosen = append(chosen, name)
		}
	}
	fixing := set["fix"]
	switch {
	case *report && (fixing || fs.NArg() > 0):
		return command{}, errors.New("--report cannot be combined with --fix or a dump path")
	case set["country"] && (*report || fixing):
		return command{}, errors.New("--country only goes with a dump import")
	case set["country"] && strings.TrimSpace(*country) == "":
		return command{}, errors.New("--country needs a country name")
	case *report && len(chosen) > 0:
		return command{}, errors.New("a field flag only goes with --fix")
	case *report:
		return command{mode: modeReport, reportPath: *out}, nil
	case fixing:
		if *barcode == "" {
			return command{}, errors.New("--fix needs a barcode")
		}
		if fs.NArg() > 0 {
			return command{}, fmt.Errorf("unexpected argument %q", fs.Arg(0))
		}
		if len(chosen) != 1 {
			return command{}, fmt.Errorf("--fix needs exactly one field flag (%s)", strings.Join(products.FixableFields(), ", "))
		}
		return command{mode: modeFix, barcode: *barcode, field: chosen[0], value: *fieldFlags[chosen[0]]}, nil
	case len(chosen) > 0:
		return command{}, errors.New("a field flag only goes with --fix")
	case set["out"]:
		return command{}, errors.New("--out only goes with --report")
	case fs.NArg() == 1:
		return command{mode: modeSync, dumpPath: fs.Arg(0), country: strings.TrimSpace(*country)}, nil
	case fs.NArg() > 1:
		return command{}, fmt.Errorf("unexpected argument %q", fs.Arg(1))
	default:
		return command{}, errors.New("give a dump path, --report or --fix")
	}
}

// gapsCSV writes the gaps report: one header row, then one row per product.
type gapsCSV struct {
	w    *csv.Writer
	rows int
	head bool
}

func newGapsCSV(w io.Writer) *gapsCSV { return &gapsCSV{w: csv.NewWriter(w)} }

// Write adds one gap, writing the header first. The text columns come from OFF, which anyone can edit,
// so a value that a spreadsheet would read as a formula is defused with a leading apostrophe.
func (g *gapsCSV) Write(gap products.Gap) error {
	if !g.head {
		if err := g.w.Write([]string{"barcode", "name", "brand", "missing"}); err != nil {
			return err
		}
		g.head = true
	}
	g.rows++
	return g.w.Write([]string{gap.Barcode, safeCell(gap.Name), safeCell(gap.Brand), strings.Join(gap.Missing, ";")})
}

// Flush finishes the file; an empty report still gets its header.
func (g *gapsCSV) Flush() error {
	if !g.head {
		if err := g.w.Write([]string{"barcode", "name", "brand", "missing"}); err != nil {
			return err
		}
		g.head = true
	}
	g.w.Flush()
	return g.w.Error()
}

func safeCell(s string) string {
	if s != "" && strings.ContainsRune("=+-@\t\r", rune(s[0])) {
		return "'" + s
	}
	return s
}
