package main

import (
	"example.com/lean-tracker/apps/api/gen/openapi"
	"example.com/lean-tracker/apps/api/modules/account"
	"example.com/lean-tracker/apps/api/modules/auth"
	"example.com/lean-tracker/apps/api/modules/products"
	"example.com/lean-tracker/apps/api/modules/sync"
	"example.com/lean-tracker/apps/api/platform/httpapi"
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
