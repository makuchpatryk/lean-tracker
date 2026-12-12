// Command offsync maintains the Open Food Facts part of the products table. It is run by hand by the
// author, never by the API:
//
//	offsync [--country poland] <dump.jsonl[.gz]>      import a dump (only products of one country)
//	offsync --report [--out gaps.csv]                 write the products without name or kcal as CSV
//	offsync --fix <barcode> --kcal_per_100 52         set a field and protect it from later imports
//
// It reads DATABASE_URL like the API and takes one database lock for every mode, so two runs never
// overlap. It is the second entry point of the API application and its composition root (AD13).
package main

import (
	"context"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"os"
	"os/signal"
	"strings"
	"syscall"

	"example.com/lean-tracker/apps/api/internal/kernel/clock"
	"example.com/lean-tracker/apps/api/internal/platform/config"
	"example.com/lean-tracker/apps/api/internal/platform/database"
	"example.com/lean-tracker/apps/api/internal/products"
)

// Exit codes: 3 tells a script that another run holds the lock.
const (
	exitOK     = 0
	exitFailed = 1
	exitUsage  = 2
	exitLocked = 3
)

// tools is what a command needs from the products module; *products.Offsync satisfies it.
type tools interface {
	Sync(ctx context.Context, dumpPath, country string) (products.SyncReport, error)
	Report(ctx context.Context, emit func(products.Gap) error) error
	Fix(ctx context.Context, barcode, field, value string) error
}

func main() {
	slog.SetDefault(slog.New(slog.NewJSONHandler(os.Stderr, nil)))
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	os.Exit(runWithDatabase(ctx, os.Args[1:], os.Getenv, os.Stdout, os.Stderr))
}

// runWithDatabase is the composition root: it parses the command first (a usage error needs no
// database), then connects and runs it.
func runWithDatabase(ctx context.Context, args []string, getenv func(string) string, stdout, stderr io.Writer) int {
	cmd, err := parseArgs(args)
	if err != nil {
		_, _ = fmt.Fprintln(stderr, "offsync:", err)
		_, _ = fmt.Fprintf(stderr, usage, strings.Join(products.FixableFields(), ", "))
		return exitUsage
	}
	url, err := config.LoadDatabaseURL(getenv)
	if err != nil {
		_, _ = fmt.Fprintln(stderr, "offsync:", err)
		return exitFailed
	}
	pool, err := database.Open(ctx, url)
	if err != nil {
		_, _ = fmt.Fprintln(stderr, "offsync:", err)
		return exitFailed
	}
	defer pool.Close()
	return run(ctx, cmd, products.NewOffsync(pool, clock.System{}), stdout, stderr)
}

// run executes a parsed command and returns the exit code.
func run(ctx context.Context, cmd command, t tools, stdout, stderr io.Writer) int {
	var err error
	switch cmd.mode {
	case modeSync:
		var report products.SyncReport
		report, err = t.Sync(ctx, cmd.dumpPath, cmd.country)
		if err == nil {
			_, _ = fmt.Fprintf(stdout, "synced: %d records, %d without a barcode skipped, %d incomplete (hidden), %d gone from OFF (hidden)\n",
				report.Records, report.Skipped, report.Incomplete, report.Hidden)
		}
	case modeReport:
		err = writeReport(ctx, t, cmd.reportPath, stdout)
	case modeFix:
		err = t.Fix(ctx, cmd.barcode, cmd.field, cmd.value)
		if err == nil {
			_, _ = fmt.Fprintf(stdout, "fixed: %s of %s set; later syncs keep it\n", cmd.field, cmd.barcode)
		}
	}
	switch {
	case err == nil:
		return exitOK
	case errors.Is(err, products.ErrLocked):
		_, _ = fmt.Fprintln(stderr, "offsync: another offsync run is in progress; try again when it ends")
		return exitLocked
	case errors.Is(err, products.ErrProductNotFound):
		_, _ = fmt.Fprintf(stderr, "offsync: no OFF product with barcode %s\n", cmd.barcode)
		return exitFailed
	default:
		_, _ = fmt.Fprintln(stderr, "offsync:", err)
		return exitFailed
	}
}

// writeReport streams the gaps into the CSV file at path.
func writeReport(ctx context.Context, t tools, path string, stdout io.Writer) (err error) {
	file, err := os.OpenFile(path, os.O_WRONLY|os.O_CREATE|os.O_TRUNC, 0o600) // #nosec G304 -- the path is the operator's own flag
	if err != nil {
		return fmt.Errorf("create report: %w", err)
	}
	defer func() {
		if closeErr := file.Close(); err == nil {
			err = closeErr
		}
	}()
	out := newGapsCSV(file)
	if err := t.Report(ctx, out.Write); err != nil {
		return err
	}
	if err := out.Flush(); err != nil {
		return err
	}
	_, _ = fmt.Fprintf(stdout, "report: %d products without name or kcal written to %s\n", out.rows, path)
	return nil
}
