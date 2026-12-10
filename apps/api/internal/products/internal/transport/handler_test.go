package transport_test

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"example.com/lean-tracker/apps/api/internal/gen/openapi"
	"example.com/lean-tracker/apps/api/internal/kernel/requestuser"
	"example.com/lean-tracker/apps/api/internal/products/internal/application"
	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
	"example.com/lean-tracker/apps/api/internal/products/internal/transport"
)

const (
	me      = "00000000-0000-4000-8000-000000000001"
	other   = "00000000-0000-4000-8000-000000000002"
	idMine  = "10000000-0000-4000-8000-000000000001"
	idTheir = "10000000-0000-4000-8000-000000000002"
)

func ptr(v float64) *float64 { return &v }

// fakeRepo is an in-memory application.Repository; err, when set, fails every call.
type fakeRepo struct {
	products map[string]domain.Product
	err      error
}

func newRepo(ps ...domain.Product) *fakeRepo {
	r := &fakeRepo{products: map[string]domain.Product{}}
	for _, p := range ps {
		r.products[p.ID] = p
	}
	return r
}

func (r *fakeRepo) visible(userID string) []domain.Product {
	var out []domain.Product
	for _, p := range r.products {
		if p.DeletedAt == nil && domain.Visible(p, userID) {
			out = append(out, p)
		}
	}
	return out
}

func (r *fakeRepo) Search(_ context.Context, userID, query string) ([]domain.Product, error) {
	if r.err != nil {
		return nil, r.err
	}
	var out []domain.Product
	for _, p := range r.visible(userID) {
		if strings.Contains(strings.ToLower(p.Fields.Name), strings.ToLower(query)) {
			out = append(out, p)
		}
	}
	return out, nil
}

func (r *fakeRepo) ByBarcode(_ context.Context, userID, barcode string) ([]domain.Product, error) {
	if r.err != nil {
		return nil, r.err
	}
	var out []domain.Product
	for _, p := range r.visible(userID) {
		if p.Fields.Barcode == barcode {
			out = append(out, p)
		}
	}
	return out, nil
}

// notUnderTest holds a nil interface for every route this package does not test: a stray call panics and
// fails the test, and a new route in the contract does not break compilation. It sits one level deeper
// than the handler, so the handler's methods win the promotion.
type notUnderTest struct{ openapi.StrictServerInterface }

// testAPI completes the generated server interface: the products handler under test plus unused routes.
type testAPI struct {
	*transport.Handler
	notUnderTest
}

// newServer serves the generated strict handler. A request with the X-Test-User header gets that user
// id in its context, as the JWT middleware would set it; one without gets none.
func newServer(repo *fakeRepo) http.Handler {
	h := transport.NewHandler(application.NewSearch(repo), application.NewLookupBarcode(repo))
	mux := http.NewServeMux()
	openapi.HandlerWithOptions(openapi.NewStrictHandler(testAPI{Handler: h}, nil), openapi.StdHTTPServerOptions{BaseRouter: mux})
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if user := r.Header.Get("X-Test-User"); user != "" {
			r = r.WithContext(requestuser.WithUserID(r.Context(), user))
		}
		mux.ServeHTTP(w, r)
	})
}

func do(t *testing.T, srv http.Handler, method, path, body, user string) *httptest.ResponseRecorder {
	t.Helper()
	req := httptest.NewRequestWithContext(t.Context(), method, path, strings.NewReader(body))
	req.Header.Set("Content-Type", "application/json")
	if user != "" {
		req.Header.Set("X-Test-User", user)
	}
	rec := httptest.NewRecorder()
	srv.ServeHTTP(rec, req)
	return rec
}

func decodeError(t *testing.T, rec *httptest.ResponseRecorder) openapi.Error {
	t.Helper()
	var e openapi.Error
	if err := json.Unmarshal(rec.Body.Bytes(), &e); err != nil {
		t.Fatalf("decode error body %q: %v", rec.Body.String(), err)
	}
	return e
}

func decodeList(t *testing.T, rec *httptest.ResponseRecorder) openapi.ProductList {
	t.Helper()
	var l openapi.ProductList
	if err := json.Unmarshal(rec.Body.Bytes(), &l); err != nil {
		t.Fatalf("decode list %q: %v", rec.Body.String(), err)
	}
	return l
}

func ownProduct(id, owner, name, barcode string, shared bool) domain.Product {
	return domain.Product{
		ID: id, Source: domain.SourceOwn, OwnerID: owner, IsShared: shared,
		Fields:    domain.Fields{Name: name, Barcode: barcode, BaseUnit: domain.UnitGram, Kcal: ptr(100)},
		UpdatedAt: time.Date(2026, 12, 1, 0, 0, 0, 0, time.UTC),
	}
}

func offProduct(id, name, barcode string) domain.Product {
	return domain.Product{
		ID: id, Source: domain.SourceOff,
		Fields: domain.Fields{Name: name, Barcode: barcode, BaseUnit: domain.UnitMillilitre, Kcal: ptr(40)},
	}
}

func TestEveryRouteWithoutUserIs401(t *testing.T) {
	srv := newServer(newRepo())
	for _, tc := range []struct{ method, path, body string }{
		{http.MethodGet, "/v1/products/search?q=sk", ""},
		{http.MethodGet, "/v1/products/barcode/12345678", ""},
	} {
		if rec := do(t, srv, tc.method, tc.path, tc.body, ""); rec.Code != http.StatusUnauthorized {
			t.Errorf("%s %s: status = %d, want 401", tc.method, tc.path, rec.Code)
		}
	}
}

func TestSearchReturnsVisibleProductsOnly(t *testing.T) {
	// FR-006: another user's private product is not returned.
	srv := newServer(newRepo(
		ownProduct(idMine, me, "Skyr mine", "", false),
		ownProduct(idTheir, other, "Skyr private", "", false),
	))

	rec := do(t, srv, http.MethodGet, "/v1/products/search?q=sky", "", me)

	if rec.Code != http.StatusOK {
		t.Fatalf("status = %d, want 200", rec.Code)
	}
	items := decodeList(t, rec).Items
	if len(items) != 1 || items[0].Name != "Skyr mine" || !items[0].IsMine {
		t.Errorf("items = %+v", items)
	}
}

func TestSearchNoMatchIsAnEmptyListNotNull(t *testing.T) {
	rec := do(t, newServer(newRepo()), http.MethodGet, "/v1/products/search?q=nothing", "", me)

	if rec.Code != http.StatusOK || !strings.Contains(rec.Body.String(), `"items":[]`) {
		t.Errorf("status %d body %s, want 200 with an empty items array", rec.Code, rec.Body.String())
	}
}

func TestSearchShortQueryIsValidationError(t *testing.T) {
	rec := do(t, newServer(newRepo()), http.MethodGet, "/v1/products/search?q=a", "", me)

	if rec.Code != http.StatusBadRequest {
		t.Fatalf("status = %d, want 400", rec.Code)
	}
	if e := decodeError(t, rec); e.Code != openapi.ErrorCodeVALIDATIONERROR || e.Message != "q must be 2 to 30 characters." {
		t.Errorf("error = %+v", e)
	}
}

func TestBarcodeReturnsCandidatesInOrder(t *testing.T) {
	// Q16, FR-005: own first, then shared, then OFF; an OFF product maps ml and is not mine.
	srv := newServer(newRepo(
		offProduct("10000000-0000-4000-8000-0000000000a1", "Off", "12345678"),
		ownProduct(idTheir, other, "Shared", "12345678", true),
		ownProduct(idMine, me, "Mine", "12345678", false),
	))

	rec := do(t, srv, http.MethodGet, "/v1/products/barcode/12345678", "", me)

	if rec.Code != http.StatusOK {
		t.Fatalf("status = %d, want 200", rec.Code)
	}
	items := decodeList(t, rec).Items
	if len(items) != 3 || items[0].Name != "Mine" || items[1].Name != "Shared" || items[2].Name != "Off" {
		t.Fatalf("items = %+v", items)
	}
	if off := items[2]; off.Source != openapi.ProductSourceOff || off.IsMine || off.BaseUnit != openapi.BaseUnitMl {
		t.Errorf("OFF item = %+v", off)
	}
}

func TestBarcodeUnknownIsEmptyAndMalformedIs400(t *testing.T) {
	srv := newServer(newRepo())
	if rec := do(t, srv, http.MethodGet, "/v1/products/barcode/99999999", "", me); rec.Code != http.StatusOK {
		t.Errorf("unknown barcode: status = %d, want 200", rec.Code)
	}
	rec := do(t, srv, http.MethodGet, "/v1/products/barcode/12ab", "", me)
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("malformed barcode: status = %d, want 400", rec.Code)
	}
	if e := decodeError(t, rec); e.Code != openapi.ErrorCodeVALIDATIONERROR || e.Message != "barcode must be 8 to 13 digits." {
		t.Errorf("error = %+v", e)
	}
}

func TestRepositoryFailureIs500WithoutLeakingTheCause(t *testing.T) {
	repo := newRepo()
	repo.err = errors.New("pq: connection to 10.0.0.5 refused")

	rec := do(t, newServer(repo), http.MethodGet, "/v1/products/search?q=skyr", "", me)

	if rec.Code != http.StatusInternalServerError {
		t.Fatalf("status = %d, want 500", rec.Code)
	}
	if strings.Contains(rec.Body.String(), "10.0.0.5") {
		t.Errorf("the body leaks the cause: %s", rec.Body.String())
	}
	if e := decodeError(t, rec); e.Code != openapi.ErrorCodeINTERNALERROR {
		t.Errorf("code = %s, want INTERNAL_ERROR", e.Code)
	}
}
