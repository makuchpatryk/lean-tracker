package infrastructure_test

import (
	"context"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
	"example.com/lean-tracker/apps/api/internal/products/internal/infrastructure"
)

type fixedClock struct{ now time.Time }

func (c fixedClock) Now() time.Time { return c.now }

var offNow = time.Date(2026, 12, 18, 10, 0, 0, 0, time.UTC)

// searchAnswer is a Search-a-licious answer, recorded from search.openfoodfacts.org and trimmed: brands is
// a list of tags, numbers are numbers, one hit is sold in Poland, one has no kcal, one has no name.
const searchAnswer = `{"hits":[
 {"code":"5400119538442","brands":["xx:DELHAIZE"],"product_quantity_unit":"g","serving_quantity":100.0,
  "countries_tags":["en:belgium"],
  "nutriments":{"energy-kcal_100g":62.0,"fat_100g":0.5,"carbohydrates_100g":4.0,"proteins_100g":11.0},"product_name":"SKYR"},
 {"code":"5900820000011","brands":["xx:piatnica","xx:other"],"countries_tags":["en:poland"],
  "nutriments":{"energy-kcal_100g":"57","fat_100g":0.2,"carbohydrates_100g":3.9,"proteins_100g":10.5},"product_name":"Skyr naturalny"},
 {"code":"4316268627979","brands":["xx:skyr"],"nutriments":{"fat_100g":0.2},"product_name":"No kcal"},
 {"code":"4316268627980","brands":["xx:skyr"],"nutriments":{"energy-kcal_100g":65},"product_name":""},
 {"code":"12","nutriments":{"energy-kcal_100g":65},"product_name":"Bad code"}
],"page":1,"page_size":30,"count":5}`

// productAnswer is a product API answer: brands is a string, the product sits under "product".
const productAnswer = `{"code":"5400119538442","status":1,"product":{"brands":"Delhaize, Other","code":"5400119538442",
 "countries_tags":["en:belgium"],"product_quantity_unit":"ml","serving_quantity":"250",
 "nutriments":{"energy-kcal_100g":62,"proteins_100g":11,"fat_100g":0.5,"carbohydrates_100g":4},"product_name":"Skyr"}}`

type offServer struct {
	*httptest.Server
	requests []*http.Request
}

func newOFFServer(t *testing.T, handler http.HandlerFunc) (*infrastructure.OFFClient, *offServer) {
	t.Helper()
	s := &offServer{}
	s.Server = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		s.requests = append(s.requests, r)
		handler(w, r)
	}))
	t.Cleanup(s.Close)
	client := infrastructure.NewOFFClient(s.Client(), fixedClock{offNow}, "me@example.com").
		WithBaseURLs(s.URL+"/search", s.URL+"/product/")
	return client, s
}

func answer(status int, body string) http.HandlerFunc {
	return func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(status)
		_, _ = w.Write([]byte(body))
	}
}

func TestOFFClientSearchMapsOrdersAndDropsIncomplete(t *testing.T) {
	// FR-007: incomplete hits are dropped; Q18: the one sold in Poland comes first.
	client, srv := newOFFServer(t, answer(http.StatusOK, searchAnswer))
	got, err := client.Search(context.Background(), "skyr natural")
	if err != nil {
		t.Fatal(err)
	}
	if len(got) != 2 || got[0].Fields.Barcode != "5900820000011" || got[1].Fields.Barcode != "5400119538442" {
		t.Fatalf("got %+v, want the Polish product, then the Belgian one", got)
	}
	pl := got[0]
	if pl.Source != domain.SourceOff || pl.ID != domain.OFFID("5900820000011") || !pl.UpdatedAt.Equal(offNow) {
		t.Errorf("product = %+v", pl)
	}
	if pl.Fields.Name != "Skyr naturalny" || pl.Fields.Brand != "piatnica" || *pl.Fields.Kcal != 57 || pl.Fields.Protein != 10.5 {
		t.Errorf("fields = %+v", pl.Fields)
	}
	if got[1].Fields.Brand != "DELHAIZE" || *got[1].Fields.ServingSize != 100 {
		t.Errorf("fields = %+v", got[1].Fields)
	}
	q := srv.requests[0].URL.Query()
	if q.Get("q") != "skyr natural" || q.Get("page_size") != "30" || !strings.Contains(q.Get("fields"), "nutriments") {
		t.Errorf("query = %v", q)
	}
	if ua := srv.requests[0].Header.Get("User-Agent"); ua != "LeanTracker/1.0 (me@example.com)" {
		t.Errorf("User-Agent = %q", ua)
	}
}

func TestOFFClientUserAgentWithoutContact(t *testing.T) {
	_, srv := newOFFServer(t, answer(http.StatusOK, `{"hits":[]}`))
	client := infrastructure.NewOFFClient(srv.Client(), fixedClock{offNow}, "  ").WithBaseURLs(srv.URL+"/search", srv.URL+"/product/")
	if got, err := client.Search(context.Background(), "skyr"); err != nil || len(got) != 0 {
		t.Fatalf("got %v, %v, want an empty answer", got, err)
	}
	if ua := srv.requests[0].Header.Get("User-Agent"); ua != "LeanTracker/1.0" {
		t.Errorf("User-Agent = %q, want no parentheses", ua)
	}
}

func TestOFFClientByBarcodeMapsProduct(t *testing.T) {
	client, srv := newOFFServer(t, answer(http.StatusOK, productAnswer))
	p, err := client.ByBarcode(context.Background(), "5400119538442")
	if err != nil || p == nil {
		t.Fatalf("got %v, %v", p, err)
	}
	if p.ID != domain.OFFID("5400119538442") || p.Fields.Name != "Skyr" || p.Fields.Brand != "Delhaize" ||
		p.Fields.BaseUnit != domain.UnitMillilitre || *p.Fields.ServingSize != 250 || *p.Fields.Kcal != 62 {
		t.Errorf("product = %+v", p)
	}
	if srv.requests[0].URL.Path != "/product/5400119538442" {
		t.Errorf("path = %s", srv.requests[0].URL.Path)
	}
}

func TestOFFClientByBarcodeUnknownOrIncompleteIsNil(t *testing.T) {
	notFound := `{"code":"5900512320020","status":0,"status_verbose":"product not found"}`
	noKcal := `{"status":1,"product":{"product_name":"Skyr","nutriments":{"fat_100g":1}}}`
	for name, tc := range map[string]struct {
		status int
		body   string
	}{
		"status 0": {http.StatusOK, notFound}, "http 404": {http.StatusNotFound, notFound}, "no kcal": {http.StatusOK, noKcal},
	} {
		client, _ := newOFFServer(t, answer(tc.status, tc.body))
		if p, err := client.ByBarcode(context.Background(), "5900512320020"); err != nil || p != nil {
			t.Errorf("%s: got %v, %v, want nil and no error", name, p, err)
		}
	}
}

func TestOFFClientRateLimitIsItsOwnError(t *testing.T) {
	client, _ := newOFFServer(t, answer(http.StatusTooManyRequests, ""))
	if _, err := client.Search(context.Background(), "skyr"); !errors.Is(err, infrastructure.ErrOFFRateLimited) {
		t.Errorf("search: want ErrOFFRateLimited, got %v", err)
	}
	if _, err := client.ByBarcode(context.Background(), "12345678"); !errors.Is(err, infrastructure.ErrOFFRateLimited) {
		t.Errorf("barcode: want ErrOFFRateLimited, got %v", err)
	}
}

func TestOFFClientErrorsAreErrors(t *testing.T) {
	for name, tc := range map[string]struct {
		status int
		body   string
	}{
		"server error": {http.StatusInternalServerError, "oops"}, "bad json": {http.StatusOK, "{not json"},
	} {
		client, _ := newOFFServer(t, answer(tc.status, tc.body))
		if _, err := client.Search(context.Background(), "skyr"); err == nil || errors.Is(err, infrastructure.ErrOFFRateLimited) {
			t.Errorf("%s: want a plain error, got %v", name, err)
		}
	}
}

func TestOFFClientTimeoutDoesNotLeakQuery(t *testing.T) {
	// Q14: the call is bound by the context; the error must not carry the URL, which holds the query.
	client, _ := newOFFServer(t, func(w http.ResponseWriter, r *http.Request) { <-r.Context().Done() })
	ctx, cancel := context.WithTimeout(context.Background(), 50*time.Millisecond)
	defer cancel()
	_, err := client.Search(ctx, "secret-query")
	if err == nil {
		t.Fatal("a call that outlives its context must fail")
	}
	if strings.Contains(err.Error(), "secret-query") {
		t.Errorf("error leaks the query: %v", err)
	}
}
