// Package transport maps the generated OpenAPI account route to the DeleteAccount use case and maps
// domain errors to contract status and error codes (ARCHITECTURE AD5).
package transport

import (
	"context"
	"errors"
	"log/slog"
	"time"

	"example.com/lean-tracker/apps/api/internal/account/internal/domain"
	"example.com/lean-tracker/apps/api/internal/gen/openapi"
	"example.com/lean-tracker/apps/api/internal/kernel/requestuser"
)

// AccountDeleter deletes the account of a user; *application.DeleteAccount implements it.
type AccountDeleter interface {
	Execute(ctx context.Context, userID string, signedInAt time.Time) error
}

// Handler implements the account route of the generated strict server.
type Handler struct{ deleter AccountDeleter }

// NewHandler returns a Handler calling the use case.
func NewHandler(deleter AccountDeleter) *Handler { return &Handler{deleter: deleter} }

// DeleteAccount is DELETE /v1/account: 204 when the account is gone, 403 REAUTH_REQUIRED when the token is
// not from a recent sign-in (SEC3), 502 ACCOUNT_DELETE_FAILED when only the Auth user could not be deleted
// and the call can be repeated (FR-016). The user and the sign-in time always come from the token.
func (h *Handler) DeleteAccount(ctx context.Context, _ openapi.DeleteAccountRequestObject) (openapi.DeleteAccountResponseObject, error) {
	userID, ok := requestuser.UserID(ctx)
	if !ok {
		return openapi.DeleteAccount401JSONResponse{UnauthorizedJSONResponse: unauthorized()}, nil
	}
	signedInAt, _ := requestuser.AuthTime(ctx) // zero when the token has none: the use case refuses it
	err := h.deleter.Execute(ctx, userID, signedInAt)
	switch {
	case err == nil:
		return openapi.DeleteAccount204Response{}, nil
	case errors.Is(err, domain.ErrReauthRequired):
		return openapi.DeleteAccount403JSONResponse(openapi.Error{
			Code: openapi.ErrorCodeREAUTHREQUIRED, Message: "Sign in again to delete the account.",
		}), nil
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
