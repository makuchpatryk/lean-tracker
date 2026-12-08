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
	create *application.CreateOwn
	update *application.UpdateOwn
	remove *application.DeleteOwn
}

// NewHandler returns a Handler calling the given use cases.
func NewHandler(
	search *application.Search, lookup *application.LookupBarcode,
	create *application.CreateOwn, update *application.UpdateOwn, remove *application.DeleteOwn,
) *Handler {
	return &Handler{search: search, lookup: lookup, create: create, update: update, remove: remove}
}

// SearchProducts is GET /v1/products/search: 200 with at most 30 products, 400 for a query outside 2-30
// characters (FR-006).
func (h *Handler) SearchProducts(ctx context.Context, request openapi.SearchProductsRequestObject) (openapi.SearchProductsResponseObject, error) {
	userID, ok := requestuser.UserID(ctx)
	if !ok {
		return openapi.SearchProducts401JSONResponse{UnauthorizedJSONResponse: unauthorized()}, nil
	}
	found, err := h.search.Execute(ctx, userID, request.Params.Q)
	var invalid *domain.ValidationError
	switch {
	case err == nil:
		return openapi.SearchProducts200JSONResponse(toList(found, userID)), nil
	case errors.As(err, &invalid):
		return openapi.SearchProducts400JSONResponse(invalidBody(invalid)), nil
	default:
		return openapi.SearchProducts500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
}

// GetProductsByBarcode is GET /v1/products/barcode/{code}: 200 with the candidates (own, shared, OFF),
// empty when the barcode is unknown (FR-005).
func (h *Handler) GetProductsByBarcode(ctx context.Context, request openapi.GetProductsByBarcodeRequestObject) (openapi.GetProductsByBarcodeResponseObject, error) {
	userID, ok := requestuser.UserID(ctx)
	if !ok {
		return openapi.GetProductsByBarcode401JSONResponse{UnauthorizedJSONResponse: unauthorized()}, nil
	}
	found, err := h.lookup.Execute(ctx, userID, request.Code)
	var invalid *domain.ValidationError
	switch {
	case err == nil:
		return openapi.GetProductsByBarcode200JSONResponse(toList(found, userID)), nil
	case errors.As(err, &invalid):
		return openapi.GetProductsByBarcode400JSONResponse(invalidBody(invalid)), nil
	default:
		return openapi.GetProductsByBarcode500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
}

// CreateProduct is POST /v1/products: 201, 400 VALIDATION_ERROR, 409 DUPLICATE_BARCODE (FR-008).
func (h *Handler) CreateProduct(ctx context.Context, request openapi.CreateProductRequestObject) (openapi.CreateProductResponseObject, error) {
	userID, ok := requestuser.UserID(ctx)
	if !ok {
		return openapi.CreateProduct401JSONResponse{UnauthorizedJSONResponse: unauthorized()}, nil
	}
	if request.Body == nil {
		return openapi.CreateProduct400JSONResponse(validationBody("Request body is not valid.")), nil
	}
	b := request.Body
	fields := fieldsOf(b.Name, b.Brand, b.Barcode, b.BaseUnit, b.KcalPer100, b.ProteinPer100, b.FatPer100, b.CarbsPer100, b.ServingSize)
	created, err := h.create.Execute(ctx, userID, b.Id.String(), fields, b.IsShared != nil && *b.IsShared)
	var invalid *domain.ValidationError
	switch {
	case err == nil:
		return openapi.CreateProduct201JSONResponse(toProduct(created, userID)), nil
	case errors.As(err, &invalid):
		return openapi.CreateProduct400JSONResponse(invalidBody(invalid)), nil
	case errors.Is(err, domain.ErrIDTaken):
		return openapi.CreateProduct400JSONResponse(validationBody("id is already used.")), nil
	case errors.Is(err, domain.ErrDuplicateBarcode):
		return openapi.CreateProduct409JSONResponse(duplicateBody()), nil
	default:
		return openapi.CreateProduct500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
}

// UpdateProduct is PUT /v1/products/{id}: 200, 400, 403 FORBIDDEN (visible, not the author's), 404
// PRODUCT_NOT_FOUND (not visible), 409 DUPLICATE_BARCODE (BR-009).
func (h *Handler) UpdateProduct(ctx context.Context, request openapi.UpdateProductRequestObject) (openapi.UpdateProductResponseObject, error) {
	userID, ok := requestuser.UserID(ctx)
	if !ok {
		return openapi.UpdateProduct401JSONResponse{UnauthorizedJSONResponse: unauthorized()}, nil
	}
	if request.Body == nil {
		return openapi.UpdateProduct400JSONResponse(validationBody("Request body is not valid.")), nil
	}
	b := request.Body
	fields := fieldsOf(b.Name, b.Brand, b.Barcode, b.BaseUnit, b.KcalPer100, b.ProteinPer100, b.FatPer100, b.CarbsPer100, b.ServingSize)
	updated, err := h.update.Execute(ctx, userID, request.Id.String(), fields, b.IsShared != nil && *b.IsShared)
	var invalid *domain.ValidationError
	switch {
	case err == nil:
		return openapi.UpdateProduct200JSONResponse(toProduct(updated, userID)), nil
	case errors.As(err, &invalid):
		return openapi.UpdateProduct400JSONResponse(invalidBody(invalid)), nil
	case errors.Is(err, domain.ErrForbidden):
		return openapi.UpdateProduct403JSONResponse(forbiddenBody()), nil
	case errors.Is(err, domain.ErrNotFound):
		return openapi.UpdateProduct404JSONResponse(notFoundBody()), nil
	case errors.Is(err, domain.ErrDuplicateBarcode):
		return openapi.UpdateProduct409JSONResponse(duplicateBody()), nil
	default:
		return openapi.UpdateProduct500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
}

// DeleteProduct is DELETE /v1/products/{id}: 204, 403 FORBIDDEN, 404 PRODUCT_NOT_FOUND (BR-009).
func (h *Handler) DeleteProduct(ctx context.Context, request openapi.DeleteProductRequestObject) (openapi.DeleteProductResponseObject, error) {
	userID, ok := requestuser.UserID(ctx)
	if !ok {
		return openapi.DeleteProduct401JSONResponse{UnauthorizedJSONResponse: unauthorized()}, nil
	}
	err := h.remove.Execute(ctx, userID, request.Id.String())
	switch {
	case err == nil:
		return openapi.DeleteProduct204Response{}, nil
	case errors.Is(err, domain.ErrForbidden):
		return openapi.DeleteProduct403JSONResponse(forbiddenBody()), nil
	case errors.Is(err, domain.ErrNotFound):
		return openapi.DeleteProduct404JSONResponse(notFoundBody()), nil
	default:
		return openapi.DeleteProduct500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
}

// fieldsOf turns the wire fields into domain fields; an absent brand or barcode becomes "".
func fieldsOf(name string, brand, barcode *string, unit openapi.BaseUnit, kcal, protein, fat, carbs float64, serving *float64) domain.Fields {
	return domain.Fields{
		Name: name, Brand: deref(brand), Barcode: deref(barcode), BaseUnit: domain.BaseUnit(unit),
		Kcal: &kcal, Protein: protein, Fat: fat, Carbs: carbs, ServingSize: serving,
	}
}

func deref(s *string) string {
	if s == nil {
		return ""
	}
	return *s
}

func optional(s string) *string {
	if s == "" {
		return nil
	}
	return &s
}

func toList(products []domain.Product, userID string) openapi.ProductList {
	items := make([]openapi.Product, 0, len(products))
	for _, p := range products {
		items = append(items, toProduct(p, userID))
	}
	return openapi.ProductList{Items: items}
}

// toProduct maps a visible product to the wire shape. A visible product always has a name and kcal
// (incomplete OFF products are hidden by the repository), so the kcal dereference is safe; a missing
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

func duplicateBody() openapi.Error {
	return openapi.Error{Code: openapi.ErrorCodeDUPLICATEBARCODE, Message: "You already have a product with this barcode."}
}

func forbiddenBody() openapi.Error {
	return openapi.Error{Code: openapi.ErrorCodeFORBIDDEN, Message: "Only the author can change this product."}
}

func notFoundBody() openapi.Error {
	return openapi.Error{Code: openapi.ErrorCodePRODUCTNOTFOUND, Message: "Product not found."}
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
