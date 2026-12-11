// Package transport maps the generated OpenAPI account route to the DeleteAccount use case and maps
// domain errors to contract status and error codes (ARCHITECTURE AD5).
package transport

import (
	"context"
	"errors"
	"log/slog"

	"example.com/lean-tracker/apps/api/internal/account/internal/domain"
	"example.com/lean-tracker/apps/api/internal/gen/openapi"
	"example.com/lean-tracker/apps/api/internal/kernel/requestuser"
)

// AccountDeleter deletes the account of a user; *application.DeleteAccount implements it.
type AccountDeleter interface {
	Execute(ctx context.Context, userID string) error
}

// Handler implements the account route of the generated strict server.
type Handler struct{ deleter AccountDeleter }

// NewHandler returns a Handler calling the use case.
func NewHandler(deleter AccountDeleter) *Handler { return &Handler{deleter: deleter} }

// DeleteAccount is DELETE /v1/account: 204 when the account is gone, 502 ACCOUNT_DELETE_FAILED when
// only the Auth user could not be deleted and the call can be repeated (FR-016). The user always comes
// from the token.
func (h *Handler) DeleteAccount(ctx context.Context, _ openapi.DeleteAccountRequestObject) (openapi.DeleteAccountResponseObject, error) {
	userID, ok := requestuser.UserID(ctx)
	if !ok {
		return openapi.DeleteAccount401JSONResponse{UnauthorizedJSONResponse: unauthorized()}, nil
	}
	err := h.deleter.Execute(ctx, userID)
	switch {
	case err == nil:
		return openapi.DeleteAccount204Response{}, nil
	case errors.Is(err, domain.ErrAuthDeleteFailed):
		slog.ErrorContext(ctx, "account: auth user not deleted", "error", err)
		return openapi.DeleteAccount502JSONResponse(openapi.Error{
			Code: openapi.ErrorCodeACCOUNTDELETEFAILED, Message: "The account could not be deleted yet. Try again.",
		}), nil
	default:
		return openapi.DeleteAccount500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
}

// unauthorized is a defensive answer: the JWT middleware already rejects requests without a user.
func unauthorized() openapi.UnauthorizedJSONResponse {
	return openapi.UnauthorizedJSONResponse{Code: openapi.ErrorCodeUNAUTHORIZED, Message: "Sign in required."}
}

// internalError logs the cause and returns a fixed body that leaks nothing.
func internalError(ctx context.Context, err error) openapi.InternalErrorJSONResponse {
	slog.ErrorContext(ctx, "account: request failed", "error", err)
	return openapi.InternalErrorJSONResponse{Code: openapi.ErrorCodeINTERNALERROR, Message: "Unexpected error."}
}
