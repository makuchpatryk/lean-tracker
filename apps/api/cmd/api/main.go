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

	"example.com/lean-tracker/apps/api/internal/account"
	"example.com/lean-tracker/apps/api/internal/auth"
	"example.com/lean-tracker/apps/api/internal/diary"
	"example.com/lean-tracker/apps/api/internal/kernel/clock"
	"example.com/lean-tracker/apps/api/internal/platform/config"
	"example.com/lean-tracker/apps/api/internal/platform/database"
	"example.com/lean-tracker/apps/api/internal/platform/httpapi"
	"example.com/lean-tracker/apps/api/internal/platform/jwtauth"
	"example.com/lean-tracker/apps/api/internal/platform/ratelimit"
	"example.com/lean-tracker/apps/api/internal/platform/userregistry"
	"example.com/lean-tracker/apps/api/internal/products"
	"example.com/lean-tracker/apps/api/internal/settings"
	"example.com/lean-tracker/apps/api/internal/sync"
)

const shutdownTimeout = 10 * time.Second

func main() {
	slog.SetDefault(slog.New(slog.NewJSONHandler(os.Stdout, nil)))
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
