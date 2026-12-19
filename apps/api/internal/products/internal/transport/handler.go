// Package transport maps the generated OpenAPI product routes to the products use cases and maps
// domain errors to contract status and error codes (ARCHITECTURE AD5).
package transport

import (
	"context"
	"errors"
	"log/slog"

	"github.com/google/uuid"

	"example.com/lean-tracker/apps/api/internal/gen/openapi"
	"example.com/lean-tracker/apps/api/internal/kernel/requestuser"
	"example.com/lean-tracker/apps/api/internal/products/internal/application"
	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

// Handler implements the product routes of the generated strict server.
type Handler struct {
	search *application.Search
	lookup *application.LookupBarcode
}

// NewHandler returns a Handler calling the given use cases.
func NewHandler(search *application.Search, lookup *application.LookupBarcode) *Handler {
	return &Handler{search: search, lookup: lookup}
}

// SearchProducts is GET /v1/products/search: 200 with at most 30 products and off_unavailable, 400 for a
// query outside 2-30 characters (FR-006).
func (h *Handler) SearchProducts(ctx context.Context, request openapi.SearchProductsRequestObject) (openapi.SearchProductsResponseObject, error) {
	userID, ok := requestuser.UserID(ctx)
	if !ok {
		return openapi.SearchProducts401JSONResponse{UnauthorizedJSONResponse: unauthorized()}, nil
	}
	found, offUnavailable, err := h.search.Execute(ctx, userID, request.Params.Q)
	var invalid *domain.ValidationError
	switch {
	case err == nil:
		return openapi.SearchProducts200JSONResponse(toList(found, offUnavailable, userID)), nil
	case errors.As(err, &invalid):
		return openapi.SearchProducts400JSONResponse(invalidBody(invalid)), nil
	default:
		return openapi.SearchProducts500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
}

// GetProductsByBarcode is GET /v1/products/barcode/{code}: 200 with the candidates (own, shared, OFF) and
// off_unavailable, empty when the barcode is unknown (FR-005).
func (h *Handler) GetProductsByBarcode(ctx context.Context, request openapi.GetProductsByBarcodeRequestObject) (openapi.GetProductsByBarcodeResponseObject, error) {
	userID, ok := requestuser.UserID(ctx)
	if !ok {
		return openapi.GetProductsByBarcode401JSONResponse{UnauthorizedJSONResponse: unauthorized()}, nil
	}
	found, offUnavailable, err := h.lookup.Execute(ctx, userID, request.Code)
	var invalid *domain.ValidationError
	switch {
	case err == nil:
		return openapi.GetProductsByBarcode200JSONResponse(toList(found, offUnavailable, userID)), nil
	case errors.As(err, &invalid):
		return openapi.GetProductsByBarcode400JSONResponse(invalidBody(invalid)), nil
	default:
		return openapi.GetProductsByBarcode500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
}

// optional maps the empty string to an absent value.
func optional(s string) *string {
	if s == "" {
		return nil
	}
	return &s
}

func toList(products []domain.Product, offUnavailable bool, userID string) openapi.ProductList {
	items := make([]openapi.Product, 0, len(products))
	for _, p := range products {
		items = append(items, toProduct(p, userID))
	}
	return openapi.ProductList{Items: items, OffUnavailable: offUnavailable}
}

// toProduct maps a visible product to the wire shape. A visible product always has a name and kcal
// (incomplete OFF records are dropped by the OFF adapter), so the kcal dereference is safe; a missing
// value would map to 0 rather than panic.
func toProduct(p domain.Product, userID string) openapi.Product {
	var kcal float64
	if p.Fields.Kcal != nil {
		kcal = *p.Fields.Kcal
	}
	id, _ := uuid.Parse(p.ID) // ids come from uuid columns or validated request ids
	return openapi.Product{
		Id: id, Source: openapi.ProductSource(p.Source), Name: p.Fields.Name,
		Brand: optional(p.Fields.Brand), Barcode: optional(p.Fields.Barcode),
		BaseUnit: openapi.BaseUnit(p.Fields.BaseUnit), KcalPer100: kcal,
		ProteinPer100: p.Fields.Protein, FatPer100: p.Fields.Fat, CarbsPer100: p.Fields.Carbs,
		ServingSize: p.Fields.ServingSize, IsShared: p.IsShared,
		IsMine:    p.Source == domain.SourceOwn && p.OwnerID == userID,
		UpdatedAt: p.UpdatedAt,
	}
}

// The app maps the codes to its own texts; these messages are for API clients and logs.
func validationBody(message string) openapi.Error {
	return openapi.Error{Code: openapi.ErrorCodeVALIDATIONERROR, Message: message}
}

// invalidBody is the 400 body for a domain validation error; the domain message carries no closing period.
func invalidBody(err *domain.ValidationError) openapi.Error {
	return validationBody(err.Error() + ".")
}

// unauthorized is a defensive answer: the JWT middleware already rejects requests without a user.
func unauthorized() openapi.UnauthorizedJSONResponse {
	return openapi.UnauthorizedJSONResponse{Code: openapi.ErrorCodeUNAUTHORIZED, Message: "Sign in required."}
}

// internalError logs the cause (never the request body or the search text) and returns a fixed body
// that leaks nothing.
func internalError(ctx context.Context, err error) openapi.InternalErrorJSONResponse {
	slog.ErrorContext(ctx, "products: request failed", "error", err)
	return openapi.InternalErrorJSONResponse{Code: openapi.ErrorCodeINTERNALERROR, Message: "Unexpected error."}
}
