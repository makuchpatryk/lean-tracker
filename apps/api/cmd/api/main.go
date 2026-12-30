// Command api is the Lean Tracker HTTP API and its composition root: it builds the platform services
// and wires them into the handler.
package main

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"example.com/lean-tracker/apps/api/kernel/clock"
	"example.com/lean-tracker/apps/api/modules/account"
	"example.com/lean-tracker/apps/api/modules/auth"
	"example.com/lean-tracker/apps/api/modules/diary"
	"example.com/lean-tracker/apps/api/modules/products"
	"example.com/lean-tracker/apps/api/modules/settings"
	"example.com/lean-tracker/apps/api/modules/sync"
	"example.com/lean-tracker/apps/api/platform/config"
	"example.com/lean-tracker/apps/api/platform/database"
	"example.com/lean-tracker/apps/api/platform/httpapi"
	"example.com/lean-tracker/apps/api/platform/jwtauth"
	"example.com/lean-tracker/apps/api/platform/observability"
	"example.com/lean-tracker/apps/api/platform/ratelimit"
	"example.com/lean-tracker/apps/api/platform/userregistry"
)

const shutdownTimeout = 10 * time.Second

func main() {
	// Before the config is read there is no project id and no version, but a config error must be logged as well.
	slog.SetDefault(newLogger("", ""))
	if err := run(os.Getenv); err != nil {
		slog.Error("api stopped", "error", err)
		os.Exit(1)
	}
}

func run(getenv func(string) string) error {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()

	cfg, err := config.Load(getenv)
	if err != nil {
		return err
	}
	slog.SetDefault(newLogger(cfg.GCPProjectID, cfg.AppVersion))
	pool, err := database.Open(ctx, cfg.DatabaseURL)
	if err != nil {
		return err
	}
	defer pool.Close()
	limiter, err := ratelimit.Open(cfg.RedisURL)
	if err != nil {
		return err
	}
	defer func() { _ = limiter.Close() }()
	authAdmin, err := account.NewAuthAdmin(cfg.AuthProvider, cfg.AuthAdminURL, cfg.AuthAdminKey)
	if err != nil {
		return err
	}
	authHandler, err := auth.New(cfg.AuthProvider, cfg.AuthAdminURL, cfg.AuthSecretKey, limiter)
	if err != nil {
		return err
	}
	verifier, err := jwtauth.NewVerifier(ctx, jwtauth.Settings{JWKSURL: cfg.AuthJWKSURL, Audience: cfg.AuthAudience, Issuer: cfg.AuthIssuer})
	if err != nil {
		return err
	}

	// The owners of the synced collections build their stores; sync moves their records (AD4, AD11).
	entries := diary.NewSyncStore()
	stores := append([]sync.Store{entries}, products.NewSyncStores()...)
	stores = append(stores, diary.NewMealsStore(), settings.NewSyncStore())

	api := apiServer{
		HealthServer:   httpapi.NewHealthServer(pool),
		ProductHandler: products.New(pool, &http.Client{}, clock.System{}, limiter, cfg.OFFContact),
		Handler:        sync.New(pool, clock.System{}, limiter, entries, stores...),
		AccountHandler: account.New(pool, authAdmin, clock.System{}),
		AuthHandler:    authHandler,
	}
	server := &http.Server{
		Addr:              ":" + cfg.Port,
		Handler:           auth.WithCaller(httpapi.NewHandler(verifier, userregistry.New(pool), api)),
		ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout:       15 * time.Second,
		WriteTimeout:      15 * time.Second,
		IdleTimeout:       60 * time.Second,
	}
	serveErr := make(chan error, 1)
	go func() {
		slog.Info("api listening", "port", cfg.Port)
		serveErr <- server.ListenAndServe()
	}()

	select {
	case err := <-serveErr:
		return fmt.Errorf("listen: %w", err)
	case <-ctx.Done():
	}
	shutdownCtx, cancel := context.WithTimeout(context.Background(), shutdownTimeout)
	defer cancel()
	if err := server.Shutdown(shutdownCtx); err != nil && !errors.Is(err, http.ErrServerClosed) {
		return fmt.Errorf("shutdown: %w", err)
	}
	return nil
}

// newLogger writes the logs for Cloud Logging (AD23) to stdout; a known version is on every line.
func newLogger(gcpProjectID, version string) *slog.Logger {
	logger := slog.New(observability.NewHandler(os.Stdout, gcpProjectID))
	if version == "" {
		return logger
	}
	return logger.With("version", version)
}
