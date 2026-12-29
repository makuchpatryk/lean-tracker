// Package transport maps the generated OpenAPI auth routes to the auth use cases and maps domain errors to
// contract status and error codes (ARCHITECTURE AD5). It never logs an email, a password or a token.
package transport

import (
	"context"
	"errors"
	"log/slog"
	"strings"
	"unicode/utf8"

	"github.com/google/uuid"

	"example.com/lean-tracker/apps/api/internal/auth/internal/application"
	"example.com/lean-tracker/apps/api/internal/auth/internal/domain"
	"example.com/lean-tracker/apps/api/internal/gen/openapi"
	"example.com/lean-tracker/apps/api/internal/kernel/limits"
)

// UseCases are the use cases behind the auth routes.
type UseCases struct {
	SignUp       *application.SignUp
	SignIn       *application.SignIn
	StartOAuth   *application.StartOAuth
	Exchange     *application.Exchange
	Refresh      *application.Refresh
	RequestReset *application.RequestReset
	SetPassword  *application.SetPassword
	SignOut      *application.SignOut
}

// Handler implements the auth routes of the generated strict server. Its routes need WithCaller in front.
type Handler struct{ use UseCases }

// NewHandler returns a Handler calling the use cases.
func NewHandler(use UseCases) *Handler { return &Handler{use: use} }

// AuthSignUp is POST /v1/auth/sign-up.
func (h *Handler) AuthSignUp(ctx context.Context, request openapi.AuthSignUpRequestObject) (openapi.AuthSignUpResponseObject, error) {
	body := request.Body
	if body == nil || !validEmail(body.Email) || !validPassword(body.Password) || !validDeviceKey(body.DeviceKey) {
		return openapi.AuthSignUp400JSONResponse{AuthInvalidJSONResponse: invalid()}, nil
	}
	credentials := application.Credentials{Email: body.Email, Password: body.Password}
	session, err := h.use.SignUp.Execute(ctx, callerOf(ctx).ip, credentials, body.DeviceKey)
	switch {
	case err == nil && session == nil:
		return openapi.AuthSignUp200JSONResponse{}, nil
	case err == nil:
		out, err := sessionBody(*session)
		if err != nil {
			return openapi.AuthSignUp500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
		}
		return openapi.AuthSignUp200JSONResponse{Session: &out}, nil
	case errors.Is(err, domain.ErrEmailTaken):
		return openapi.AuthSignUp409JSONResponse{Code: openapi.ErrorCodeEMAILALREADYREGISTERED, Message: "This email is already registered."}, nil
	case errors.Is(err, domain.ErrRateLimited):
		return openapi.AuthSignUp429JSONResponse{AuthRateLimitedJSONResponse: rateLimited()}, nil
	case errors.Is(err, domain.ErrRejected):
		return openapi.AuthSignUp400JSONResponse{AuthInvalidJSONResponse: rejected(ctx, err)}, nil
	case errors.Is(err, domain.ErrUnavailable):
		return openapi.AuthSignUp503JSONResponse{AuthUnavailableJSONResponse: unavailable(ctx, err)}, nil
	default:
		return openapi.AuthSignUp500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
}

// AuthSignIn is POST /v1/auth/sign-in.
func (h *Handler) AuthSignIn(ctx context.Context, request openapi.AuthSignInRequestObject) (openapi.AuthSignInResponseObject, error) {
	body := request.Body
	if body == nil || !validEmail(body.Email) || !validPassword(body.Password) {
		return openapi.AuthSignIn400JSONResponse{AuthInvalidJSONResponse: invalid()}, nil
	}
	session, err := h.use.SignIn.Execute(ctx, callerOf(ctx).ip, application.Credentials{Email: body.Email, Password: body.Password})
	switch {
	case err == nil:
		out, err := sessionBody(session)
		if err != nil {
			return openapi.AuthSignIn500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
		}
		return openapi.AuthSignIn200JSONResponse(out), nil
	case errors.Is(err, domain.ErrWrongCredentials):
		return openapi.AuthSignIn401JSONResponse{Code: openapi.ErrorCodeWRONGCREDENTIALS, Message: "Wrong email or password."}, nil
	case errors.Is(err, domain.ErrEmailNotConfirmed):
		return openapi.AuthSignIn403JSONResponse{Code: openapi.ErrorCodeEMAILNOTCONFIRMED, Message: "Confirm the email first."}, nil
	case errors.Is(err, domain.ErrRateLimited):
		return openapi.AuthSignIn429JSONResponse{AuthRateLimitedJSONResponse: rateLimited()}, nil
	case errors.Is(err, domain.ErrRejected):
		return openapi.AuthSignIn400JSONResponse{AuthInvalidJSONResponse: rejected(ctx, err)}, nil
	case errors.Is(err, domain.ErrUnavailable):
		return openapi.AuthSignIn503JSONResponse{AuthUnavailableJSONResponse: unavailable(ctx, err)}, nil
	default:
		return openapi.AuthSignIn500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
}

// AuthOauthStart is POST /v1/auth/oauth/start.
func (h *Handler) AuthOauthStart(ctx context.Context, request openapi.AuthOauthStartRequestObject) (openapi.AuthOauthStartResponseObject, error) {
	body := request.Body
	if body == nil || !validDeviceKey(body.DeviceKey) {
		return openapi.AuthOauthStart400JSONResponse{AuthInvalidJSONResponse: invalid()}, nil
	}
	providers := map[openapi.OauthProvider]domain.SocialProvider{openapi.OauthProviderGoogle: domain.Google, openapi.OauthProviderApple: domain.Apple}
	flows := map[openapi.OauthPurpose]domain.Flow{openapi.OauthPurposeSignin: domain.FlowSignIn, openapi.OauthPurposeReauth: domain.FlowReauth}
	provider, knownProvider := providers[body.Provider]
	flow, knownPurpose := flows[body.Purpose]
	if !knownProvider || !knownPurpose {
		return openapi.AuthOauthStart400JSONResponse{AuthInvalidJSONResponse: invalid()}, nil
	}
	address, err := h.use.StartOAuth.Execute(ctx, provider, flow, body.DeviceKey)
	switch {
	case err == nil:
		return openapi.AuthOauthStart200JSONResponse{Url: address}, nil
	case errors.Is(err, domain.ErrUnavailable):
		return openapi.AuthOauthStart503JSONResponse{AuthUnavailableJSONResponse: unavailable(ctx, err)}, nil
	default:
		return openapi.AuthOauthStart500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
}

// AuthExchange is POST /v1/auth/exchange.
func (h *Handler) AuthExchange(ctx context.Context, request openapi.AuthExchangeRequestObject) (openapi.AuthExchangeResponseObject, error) {
	body := request.Body
	if body == nil || !lengthIn(body.Code, 1, limits.AuthCodeMax) || !lengthIn(body.State, 1, limits.AuthStateMax) || !validDeviceKey(body.DeviceKey) {
		return openapi.AuthExchange400JSONResponse(invalid()), nil
	}
	session, flow, err := h.use.Exchange.Execute(ctx, callerOf(ctx).ip, body.Code, body.State, body.DeviceKey)
	switch {
	case err == nil:
		out, err := sessionBody(session)
		if err != nil {
			return openapi.AuthExchange500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
		}
		return openapi.AuthExchange200JSONResponse{Session: out, Flow: openapi.AuthFlow(flow)}, nil
	case errors.Is(err, domain.ErrCodeInvalid):
		return openapi.AuthExchange400JSONResponse{Code: openapi.ErrorCodeAUTHCODEINVALID, Message: "The link is not valid any more."}, nil
	case errors.Is(err, domain.ErrRateLimited):
		return openapi.AuthExchange429JSONResponse{AuthRateLimitedJSONResponse: rateLimited()}, nil
	case errors.Is(err, domain.ErrUnavailable):
		return openapi.AuthExchange503JSONResponse{AuthUnavailableJSONResponse: unavailable(ctx, err)}, nil
	default:
		return openapi.AuthExchange500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
}

// AuthRefresh is POST /v1/auth/refresh. Only a clear refusal of the provider answers 401, which signs the
// phone out.
func (h *Handler) AuthRefresh(ctx context.Context, request openapi.AuthRefreshRequestObject) (openapi.AuthRefreshResponseObject, error) {
	body := request.Body
	if body == nil || !lengthIn(body.RefreshToken, 1, limits.RefreshTokenMax) {
		return openapi.AuthRefresh400JSONResponse{AuthInvalidJSONResponse: invalid()}, nil
	}
	session, err := h.use.Refresh.Execute(ctx, callerOf(ctx).ip, body.RefreshToken)
	switch {
	case err == nil:
		out, err := sessionBody(session)
		if err != nil {
			return openapi.AuthRefresh500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
		}
		return openapi.AuthRefresh200JSONResponse(out), nil
	case errors.Is(err, domain.ErrAccountGone):
		return openapi.AuthRefresh401JSONResponse{Code: openapi.ErrorCodeACCOUNTDELETED, Message: "The account was deleted."}, nil
	case errors.Is(err, domain.ErrSessionEnded):
		return openapi.AuthRefresh401JSONResponse(unauthorized()), nil
	case errors.Is(err, domain.ErrRateLimited):
		return openapi.AuthRefresh429JSONResponse{AuthRateLimitedJSONResponse: rateLimited()}, nil
	case errors.Is(err, domain.ErrUnavailable):
		return openapi.AuthRefresh503JSONResponse{AuthUnavailableJSONResponse: unavailable(ctx, err)}, nil
	default:
		return openapi.AuthRefresh500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
}

// AuthReset is POST /v1/auth/reset: 202 whether or not the email has an account.
func (h *Handler) AuthReset(ctx context.Context, request openapi.AuthResetRequestObject) (openapi.AuthResetResponseObject, error) {
	body := request.Body
	if body == nil || !validEmail(body.Email) || !validDeviceKey(body.DeviceKey) {
		return openapi.AuthReset400JSONResponse{AuthInvalidJSONResponse: invalid()}, nil
	}
	err := h.use.RequestReset.Execute(ctx, callerOf(ctx).ip, body.Email, body.DeviceKey)
	switch {
	case err == nil:
		return openapi.AuthReset202Response{}, nil
	case errors.Is(err, domain.ErrUnavailable):
		return openapi.AuthReset503JSONResponse{AuthUnavailableJSONResponse: unavailable(ctx, err)}, nil
	default:
		return openapi.AuthReset500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
}

// AuthSetPassword is PUT /v1/auth/password for the user of the token.
func (h *Handler) AuthSetPassword(ctx context.Context, request openapi.AuthSetPasswordRequestObject) (openapi.AuthSetPasswordResponseObject, error) {
	from := callerOf(ctx)
	if from.token == "" {
		return openapi.AuthSetPassword401JSONResponse{UnauthorizedJSONResponse: unauthorized()}, nil
	}
	if request.Body == nil || !validPassword(request.Body.Password) {
		return openapi.AuthSetPassword400JSONResponse{AuthInvalidJSONResponse: invalid()}, nil
	}
	err := h.use.SetPassword.Execute(ctx, from.ip, from.token, request.Body.Password)
	switch {
	case err == nil:
		return openapi.AuthSetPassword204Response{}, nil
	case errors.Is(err, domain.ErrSessionEnded), errors.Is(err, domain.ErrAccountGone):
		return openapi.AuthSetPassword401JSONResponse{UnauthorizedJSONResponse: unauthorized()}, nil
	case errors.Is(err, domain.ErrRateLimited):
		return openapi.AuthSetPassword429JSONResponse{AuthRateLimitedJSONResponse: rateLimited()}, nil
	case errors.Is(err, domain.ErrRejected):
		return openapi.AuthSetPassword400JSONResponse{AuthInvalidJSONResponse: rejected(ctx, err)}, nil
	case errors.Is(err, domain.ErrUnavailable):
		return openapi.AuthSetPassword503JSONResponse{AuthUnavailableJSONResponse: unavailable(ctx, err)}, nil
	default:
		return openapi.AuthSetPassword500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
}

// AuthSignOut is POST /v1/auth/sign-out for the session of the token.
func (h *Handler) AuthSignOut(ctx context.Context, _ openapi.AuthSignOutRequestObject) (openapi.AuthSignOutResponseObject, error) {
	from := callerOf(ctx)
	if from.token == "" {
		return openapi.AuthSignOut401JSONResponse{UnauthorizedJSONResponse: unauthorized()}, nil
	}
	err := h.use.SignOut.Execute(ctx, from.ip, from.token)
	switch {
	case err == nil:
		return openapi.AuthSignOut204Response{}, nil
	case errors.Is(err, domain.ErrUnavailable), errors.Is(err, domain.ErrRateLimited):
		return openapi.AuthSignOut503JSONResponse{AuthUnavailableJSONResponse: unavailable(ctx, err)}, nil
	default:
		return openapi.AuthSignOut500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
}

func lengthIn(value string, minimum, maximum int) bool {
	n := utf8.RuneCountInString(value)
	return n >= minimum && n <= maximum
}

// validEmail only stops what cannot be an address; whether it is one is the provider's call.
func validEmail(value string) bool {
	return lengthIn(value, limits.EmailMin, limits.EmailMax) && strings.Contains(value, "@")
}

func validPassword(value string) bool { return lengthIn(value, limits.PasswordMin, limits.PasswordMax) }

func validDeviceKey(value string) bool {
	return lengthIn(value, limits.DeviceKeyMin, limits.DeviceKeyMax)
}

func sessionBody(s domain.Session) (openapi.Session, error) {
	id, err := uuid.Parse(s.UserID)
	if err != nil {
		return openapi.Session{}, errors.New("auth: user id is not a UUID")
	}
	out := openapi.Session{
		AccessToken: s.AccessToken, RefreshToken: s.RefreshToken, ExpiresAt: s.ExpiresAt, UserId: id,
		ReauthMethod: openapi.ReauthMethod(s.ReauthMethod),
	}
	if s.Email != "" {
		out.Email = &s.Email
	}
	return out, nil
}

func invalid() openapi.AuthInvalidJSONResponse {
	return openapi.AuthInvalidJSONResponse{Code: openapi.ErrorCodeVALIDATIONERROR, Message: "Request body is not valid."}
}

// rejected is a refusal of the provider without a contract code of its own; the cause names its error code.
func rejected(ctx context.Context, err error) openapi.AuthInvalidJSONResponse {
	slog.InfoContext(ctx, "auth: refused by the provider", "error", err)
	return openapi.AuthInvalidJSONResponse{Code: openapi.ErrorCodeVALIDATIONERROR, Message: "The value was refused."}
}

func rateLimited() openapi.AuthRateLimitedJSONResponse {
	return openapi.AuthRateLimitedJSONResponse{Code: openapi.ErrorCodeRATELIMITED, Message: "Too many attempts. Try again later."}
}

func unauthorized() openapi.UnauthorizedJSONResponse {
	return openapi.UnauthorizedJSONResponse{Code: openapi.ErrorCodeUNAUTHORIZED, Message: "Sign in required."}
}

func unavailable(ctx context.Context, err error) openapi.AuthUnavailableJSONResponse {
	slog.ErrorContext(ctx, "auth: unavailable", "error", err)
	return openapi.AuthUnavailableJSONResponse{Code: openapi.ErrorCodeAUTHUNAVAILABLE, Message: "Sign-in is not available right now. Try again later."}
}

// internalError logs the cause and returns a fixed body that leaks nothing.
func internalError(ctx context.Context, err error) openapi.InternalErrorJSONResponse {
	slog.ErrorContext(ctx, "auth: request failed", "error", err)
	return openapi.InternalErrorJSONResponse{Code: openapi.ErrorCodeINTERNALERROR, Message: "Unexpected error."}
}
