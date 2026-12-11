package transport_test

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"example.com/lean-tracker/apps/api/internal/account/internal/domain"
	"example.com/lean-tracker/apps/api/internal/account/internal/transport"
	"example.com/lean-tracker/apps/api/internal/gen/openapi"
	"example.com/lean-tracker/apps/api/internal/kernel/requestuser"
)

const me = "00000000-0000-4000-8000-000000000001"

type fakeDeleter struct {
	err   error
	calls []string
}

func (f *fakeDeleter) Execute(_ context.Context, userID string) error {
	f.calls = append(f.calls, userID)
	return f.err
}

// notUnderTest holds a nil interface for every route this package does not test.
type notUnderTest struct{ openapi.StrictServerInterface }

type testAPI struct {
	*transport.Handler
	notUnderTest
}

// serve runs DELETE /v1/account through the generated strict handler; user "" means no user in the context.
func serve(deleter *fakeDeleter, user string) *httptest.ResponseRecorder {
	mux := http.NewServeMux()
	openapi.HandlerWithOptions(openapi.NewStrictHandler(testAPI{Handler: transport.NewHandler(deleter)}, nil), openapi.StdHTTPServerOptions{BaseRouter: mux})
	req := httptest.NewRequestWithContext(context.Background(), http.MethodDelete, "/v1/account", http.NoBody)
	if user != "" {
		req = req.WithContext(requestuser.WithUserID(req.Context(), user))
	}
	rec := httptest.NewRecorder()
	mux.ServeHTTP(rec, req)
	return rec
}

func codeOf(t *testing.T, rec *httptest.ResponseRecorder) openapi.ErrorCode {
	t.Helper()
	var body openapi.Error
	if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
		t.Fatalf("decode %q: %v", rec.Body.String(), err)
	}
	return body.Code
}

func TestDeleteAccountOfTheTokenUserIs204(t *testing.T) {
	d := &fakeDeleter{}

	rec := serve(d, me)

	if rec.Code != http.StatusNoContent || rec.Body.Len() != 0 {
		t.Fatalf("status = %d body = %q, want 204 and no body", rec.Code, rec.Body.String())
	}
	if len(d.calls) != 1 || d.calls[0] != me {
		t.Fatalf("calls = %v, want one call for the token user", d.calls)
	}
}

func TestDeleteAccountWithoutUserIs401AndDeletesNothing(t *testing.T) {
	d := &fakeDeleter{}

	rec := serve(d, "")

	if rec.Code != http.StatusUnauthorized || len(d.calls) != 0 {
		t.Fatalf("status = %d calls = %v, want 401 and no call", rec.Code, d.calls)
	}
}

func TestAuthDeleteFailureIs502AccountDeleteFailed(t *testing.T) {
	rec := serve(&fakeDeleter{err: fmt.Errorf("%w: status 500", domain.ErrAuthDeleteFailed)}, me)

	if rec.Code != http.StatusBadGateway || codeOf(t, rec) != openapi.ErrorCodeACCOUNTDELETEFAILED {
		t.Fatalf("status = %d body = %s, want 502 ACCOUNT_DELETE_FAILED", rec.Code, rec.Body.String())
	}
	if strings.Contains(rec.Body.String(), "status 500") {
		t.Errorf("body %q leaks the cause", rec.Body.String())
	}
}

func TestOtherFailureIs500WithoutLeak(t *testing.T) {
	rec := serve(&fakeDeleter{err: errors.New("pq: connection to 10.0.0.5 refused")}, me)

	if rec.Code != http.StatusInternalServerError || codeOf(t, rec) != openapi.ErrorCodeINTERNALERROR || strings.Contains(rec.Body.String(), "10.0.0.5") {
		t.Fatalf("status = %d body = %s, want 500 INTERNAL_ERROR without the cause", rec.Code, rec.Body.String())
	}
}
