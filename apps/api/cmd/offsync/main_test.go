package main

import (
	"bytes"
	"context"
	"errors"
	"strings"
	"testing"

	"example.com/lean-tracker/apps/api/internal/products"
)

func TestParseArgs(t *testing.T) {
	tests := []struct {
		name    string
		args    []string
		want    command
		wantErr string // part of the message; empty means success
	}{
		{"sync", []string{"dump.jsonl.gz"}, command{mode: modeSync, dumpPath: "dump.jsonl.gz"}, ""},
		{"sync with country", []string{"--country", "Poland", "dump.jsonl.gz"}, command{mode: modeSync, dumpPath: "dump.jsonl.gz", country: "Poland"}, ""},
		{"country blank", []string{"--country", " ", "dump.jsonl.gz"}, command{}, "needs a country name"},
		{"country with report", []string{"--report", "--country", "poland"}, command{}, "only goes with a dump import"},
		{"country with fix", []string{"--fix", "5901234123457", "--name", "a", "--country", "poland"}, command{}, "only goes with a dump import"},
		{"report default file", []string{"--report"}, command{mode: modeReport, reportPath: "offsync-gaps.csv"}, ""},
		{"report with file", []string{"--report", "--out", "x.csv"}, command{mode: modeReport, reportPath: "x.csv"}, ""},
		{"fix kcal", []string{"--fix", "5901234123457", "--kcal_per_100", "52"},
			command{mode: modeFix, barcode: "5901234123457", field: "kcal_per_100", value: "52"}, ""},
		{"fix brand to empty", []string{"--fix", "5901234123457", "--brand", ""},
			command{mode: modeFix, barcode: "5901234123457", field: "brand", value: ""}, ""},
		{"fix name with spaces", []string{"--fix", "5901234123457", "--name", "Skyr naturalny"},
			command{mode: modeFix, barcode: "5901234123457", field: "name", value: "Skyr naturalny"}, ""},
		{"nothing", nil, command{}, "give a dump path"},
		{"two paths", []string{"a", "b"}, command{}, "unexpected argument"},
		{"report and fix", []string{"--report", "--fix", "5901234123457"}, command{}, "cannot be combined"},
		{"report and path", []string{"--report", "dump"}, command{}, "cannot be combined"},
		{"fix without barcode", []string{"--fix", "", "--kcal_per_100", "1"}, command{}, "needs a barcode"},
		{"fix without field", []string{"--fix", "5901234123457"}, command{}, "exactly one field flag"},
		{"fix with two fields", []string{"--fix", "5901234123457", "--name", "a", "--kcal_per_100", "1"}, command{}, "exactly one field flag"},
		{"field flag without fix", []string{"--name", "a"}, command{}, "only goes with --fix"},
		{"field flag with report", []string{"--report", "--name", "a"}, command{}, "only goes with --fix"},
		{"out without report", []string{"--out", "x.csv", "dump"}, command{}, "only goes with --report"},
		{"unknown flag", []string{"--nope"}, command{}, "flag provided but not defined"},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got, err := parseArgs(tc.args)
			if tc.wantErr != "" {
				if err == nil || !strings.Contains(err.Error(), tc.wantErr) {
					t.Fatalf("err = %v, want it to contain %q", err, tc.wantErr)
				}
				return
			}
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if got != tc.want {
				t.Errorf("command = %+v, want %+v", got, tc.want)
			}
		})
	}
}

func TestEveryFixableFieldHasAFlag(t *testing.T) {
	for _, name := range products.FixableFields() {
		got, err := parseArgs([]string{"--fix", "5901234123457", "--" + name, "1"})
		if err != nil || got.field != name {
			t.Errorf("field %s: got %+v, %v", name, got, err)
		}
	}
}

func TestGapsCSVFormat(t *testing.T) {
	var buf bytes.Buffer
	out := newGapsCSV(&buf)
	gaps := []products.Gap{
		{Barcode: "11111111", Name: "Skyr, plain", Brand: "Piątnica", Missing: []string{"kcal_per_100"}},
		{Barcode: "22222222", Name: "", Brand: "", Missing: []string{"name", "kcal_per_100"}},
	}
	for _, g := range gaps {
		if err := out.Write(g); err != nil {
			t.Fatal(err)
		}
	}
	if err := out.Flush(); err != nil {
		t.Fatal(err)
	}

	want := "barcode,name,brand,missing\n" +
		"11111111,\"Skyr, plain\",Piątnica,kcal_per_100\n" +
		"22222222,,,name;kcal_per_100\n"
	if buf.String() != want {
		t.Errorf("csv =\n%q\nwant\n%q", buf.String(), want)
	}
	if out.rows != 2 {
		t.Errorf("rows = %d, want 2", out.rows)
	}
}

func TestGapsCSVEmptyReportHasHeader(t *testing.T) {
	var buf bytes.Buffer
	out := newGapsCSV(&buf)
	if err := out.Flush(); err != nil {
		t.Fatal(err)
	}
	if buf.String() != "barcode,name,brand,missing\n" {
		t.Errorf("csv = %q, want only the header", buf.String())
	}
}

func TestGapsCSVDefusesSpreadsheetFormulas(t *testing.T) {
	// OFF data is editable by anyone; a name like =HYPERLINK(...) must not run in a spreadsheet.
	var buf bytes.Buffer
	out := newGapsCSV(&buf)
	for _, name := range []string{"=1+1", "+1", "-1", "@SUM(A1)"} {
		if err := out.Write(products.Gap{Barcode: "11111111", Name: name}); err != nil {
			t.Fatal(err)
		}
	}
	_ = out.Flush()
	for _, name := range []string{"'=1+1", "'+1", "'-1", "'@SUM(A1)"} {
		if !strings.Contains(buf.String(), ",\""+name) && !strings.Contains(buf.String(), ","+name+",") {
			t.Errorf("csv %q does not hold the defused name %q", buf.String(), name)
		}
	}
}

// fakeTools is a tools whose every call returns err.
type fakeTools struct{ err error }

func (f fakeTools) Sync(context.Context, string, string) (products.SyncReport, error) {
	return products.SyncReport{Records: 3, Incomplete: 1}, f.err
}
func (f fakeTools) Report(context.Context, func(products.Gap) error) error { return f.err }
func (f fakeTools) Fix(context.Context, string, string, string) error      { return f.err }

func TestRunExitCodesAndMessages(t *testing.T) {
	// Q12: a locked run says so and exits with its own code.
	fix := command{mode: modeFix, barcode: "11111111", field: "kcal_per_100", value: "1"}
	tests := []struct {
		name       string
		cmd        command
		err        error
		wantCode   int
		wantStdout string
		wantStderr string
	}{
		{"sync ok", command{mode: modeSync, dumpPath: "d"}, nil, exitOK, "synced: 3 records", ""},
		{"fix ok", fix, nil, exitOK, "fixed: kcal_per_100 of 11111111", ""},
		{"locked", command{mode: modeSync, dumpPath: "d"}, products.ErrLocked, exitLocked, "", "another offsync run is in progress"},
		{"unknown barcode", fix, products.ErrProductNotFound, exitFailed, "", "no OFF product with barcode 11111111"},
		{"other failure", fix, errors.New("boom"), exitFailed, "", "boom"},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			var stdout, stderr bytes.Buffer
			code := run(context.Background(), tc.cmd, fakeTools{err: tc.err}, &stdout, &stderr)
			if code != tc.wantCode {
				t.Errorf("exit code = %d, want %d", code, tc.wantCode)
			}
			if !strings.Contains(stdout.String(), tc.wantStdout) || !strings.Contains(stderr.String(), tc.wantStderr) {
				t.Errorf("stdout %q, stderr %q", stdout.String(), stderr.String())
			}
		})
	}
}
