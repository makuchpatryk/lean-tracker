package main

import (
	"example.com/lean-tracker/apps/api/internal/account"
	"example.com/lean-tracker/apps/api/internal/auth"
	"example.com/lean-tracker/apps/api/internal/gen/openapi"
	"example.com/lean-tracker/apps/api/internal/platform/httpapi"
	"example.com/lean-tracker/apps/api/internal/products"
	"example.com/lean-tracker/apps/api/internal/sync"
)

// apiServer is the whole generated API: each embedded handler brings its own routes, and the method
// names do not collide.
type apiServer struct {
	*httpapi.HealthServer
	*products.ProductHandler
	*account.AccountHandler
	*auth.AuthHandler
	*sync.Handler
}

var _ openapi.StrictServerInterface = apiServer{}
