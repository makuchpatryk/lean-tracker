package infrastructure

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"math"
	"net/http"
	"net/url"
	"regexp"
	"strconv"
	"strings"
	"time"

	"example.com/lean-tracker/apps/api/internal/kernel/clock"
	"example.com/lean-tracker/apps/api/internal/kernel/limits"
	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

const (
	// offSearchURL is Search-a-licious, the search service of Open Food Facts; the old /cgi/search.pl is
	// slow and limited to 10 requests a minute (Q2).
	offSearchURL = "https://search.openfoodfacts.org/search"
	// offProductURL is the product API; the code is appended.
	offProductURL = "https://world.openfoodfacts.org/api/v2/product/"
	// offFields are the only fields asked for: what FR-007 maps, so answers stay small.
	offFields = "code,product_name,brands,product_quantity_unit,nutriments,serving_quantity,countries_tags"
	// offTimeout bounds every call to Open Food Facts (Q14).
	offTimeout = 3 * time.Second
	// maxOFFBody caps what is read from one answer; 30 hits are about 30 KB.
	maxOFFBody = 2 << 20
)

// ErrOFFRateLimited means Open Food Facts answered HTTP 429; the guard stops asking for a while (Q12).
var ErrOFFRateLimited = errors.New("products: Open Food Facts rate limited this API")

// OFFClient asks Open Food Facts live. It is the source behind OFFGuard, which adds the cache, the brakes and the user. It is safe for
// concurrent use. Nothing that identifies the request (the query, the code) is ever logged.
type OFFClient struct {
	http       *http.Client
	clock      clock.Clock
	userAgent  string
	searchURL  string
	productURL string
}

// NewOFFClient returns a client using httpClient. Open Food Facts asks every client to name itself, so
// the User-Agent is "LeanTracker/1.0 (contact)"; an empty contact leaves the parentheses out (Q13).
func NewOFFClient(httpClient *http.Client, clk clock.Clock, contact string) *OFFClient {
	agent := "LeanTracker/1.0"
	if contact = strings.TrimSpace(contact); contact != "" {
		agent += " (" + contact + ")"
	}
	return &OFFClient{http: httpClient, clock: clk, userAgent: agent, searchURL: offSearchURL, productURL: offProductURL}
}

// WithBaseURLs returns the client talking to other servers; tests point it at httptest servers.
// productURL gets the code appended.
func (c *OFFClient) WithBaseURLs(searchURL, productURL string) *OFFClient {
	c.searchURL, c.productURL = searchURL, productURL
	return c
}

// Search asks Search-a-licious for the products whose name matches query. Incomplete products (no name
// or kcal) are dropped and the ones sold in Poland come first (FR-007, Q18).
func (c *OFFClient) Search(ctx context.Context, query string) ([]domain.Product, error) {
	params := url.Values{
		"q":         {query},
		"page_size": {strconv.Itoa(limits.SearchResultLimit)},
		"fields":    {offFields},
	}
	var answer struct {
		Hits []offItem `json:"hits"`
	}
	if _, err := c.get(ctx, c.searchURL+"?"+params.Encode(), &answer); err != nil {
		return nil, err
	}
	records := make([]domain.OFFRecord, 0, len(answer.Hits))
	for _, hit := range answer.Hits {
		records = append(records, hit.record())
	}
	now := c.clock.Now()
	var found []domain.Product
	for _, r := range domain.OrderOFF(records) {
		if p, ok := domain.OFFProduct(r, now); ok {
			found = append(found, p)
		}
	}
	return found, nil
}

// ByBarcode asks the product API for one code. It returns nil when Open Food Facts has no such product
// (HTTP 404 or status 0) or only an incomplete one.
func (c *OFFClient) ByBarcode(ctx context.Context, code string) (*domain.Product, error) {
	params := url.Values{"fields": {offFields}}
	var answer struct {
		Status  int      `json:"status"`
		Product *offItem `json:"product"`
	}
	found, err := c.get(ctx, c.productURL+url.PathEscape(code)+"?"+params.Encode(), &answer)
	if err != nil || !found || answer.Status != 1 || answer.Product == nil {
		return nil, err
	}
	record := answer.Product.record()
	record.Code = code // the answer is for the code asked, whatever it echoes
	p, ok := domain.OFFProduct(record, c.clock.Now())
	if !ok {
		return nil, nil
	}
	return &p, nil
}

// get fetches rawURL and decodes the JSON answer into out. found is false for HTTP 404.
func (c *OFFClient) get(ctx context.Context, rawURL string, out any) (found bool, err error) {
	ctx, cancel := context.WithTimeout(ctx, offTimeout)
	defer cancel()
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, rawURL, nil)
	if err != nil {
		return false, fmt.Errorf("products: Open Food Facts request: %w", unwrapURLError(err))
	}
	req.Header.Set("User-Agent", c.userAgent)
	req.Header.Set("Accept", "application/json")
	resp, err := c.http.Do(req)
	if err != nil {
		// A *url.Error carries the URL, which holds the query: keep only its cause.
		err = fmt.Errorf("products: Open Food Facts call: %w", unwrapURLError(err))
		slog.WarnContext(ctx, "products: Open Food Facts did not answer", "error", err)
		return false, err
	}
	defer func() { _ = resp.Body.Close() }()
	switch {
	case resp.StatusCode == http.StatusNotFound:
		return false, nil
	case resp.StatusCode == http.StatusTooManyRequests:
		slog.WarnContext(ctx, "products: Open Food Facts rate limited this API")
		return false, ErrOFFRateLimited
	case resp.StatusCode != http.StatusOK:
		slog.WarnContext(ctx, "products: Open Food Facts answered an error", "status", resp.StatusCode)
		return false, fmt.Errorf("products: Open Food Facts answered HTTP %d", resp.StatusCode)
	}
	if err := json.NewDecoder(io.LimitReader(resp.Body, maxOFFBody)).Decode(out); err != nil {
		slog.WarnContext(ctx, "products: Open Food Facts answer is not usable", "error", err)
		return false, fmt.Errorf("products: Open Food Facts answer: %w", err)
	}
	return true, nil
}

func unwrapURLError(err error) error {
	var urlErr *url.Error
	if errors.As(err, &urlErr) {
		return urlErr.Err
	}
	return err
}

// offItem is the part of a hit or product that FR-007 maps. Open Food Facts is inconsistent between
// services: brands is a list in a search hit and a comma separated string in the product API, numbers
// come as numbers or strings. Everything from outside is untrusted: a field of an unexpected type reads
// as missing instead of failing the whole answer.
type offItem struct {
	Code            string    `json:"code"`
	Name            flexText  `json:"product_name"`
	Brands          flexText  `json:"brands"`
	QuantityUnit    flexText  `json:"product_quantity_unit"`
	ServingQuantity flexFloat `json:"serving_quantity"`
	Countries       []string  `json:"countries_tags"`
	Nutriments      struct {
		Kcal    flexFloat `json:"energy-kcal_100g"`
		Protein flexFloat `json:"proteins_100g"`
		Fat     flexFloat `json:"fat_100g"`
		Carbs   flexFloat `json:"carbohydrates_100g"`
	} `json:"nutriments"`
}

func (i offItem) record() domain.OFFRecord {
	return domain.OFFRecord{
		Code: i.Code, Name: i.Name.first(), Brands: i.Brands.brands(), QuantityUnit: i.QuantityUnit.first(),
		Kcal: i.Nutriments.Kcal.v, Protein: i.Nutriments.Protein.v, Fat: i.Nutriments.Fat.v,
		Carbs: i.Nutriments.Carbs.v, ServingQuantity: i.ServingQuantity.v, Countries: i.Countries,
	}
}

// languagePrefix is the language code of a taxonomy tag such as "xx:delhaize" or "en:nestle".
var languagePrefix = regexp.MustCompile(`^[a-z]{2,3}:`)

// flexText reads a JSON string or a list of strings; anything else is missing.
type flexText struct{ items []string }

func (f *flexText) UnmarshalJSON(b []byte) error {
	f.items = nil
	var one string
	if json.Unmarshal(b, &one) == nil {
		f.items = []string{strings.TrimSpace(one)}
		return nil
	}
	var many []string
	if json.Unmarshal(b, &many) == nil {
		for _, s := range many {
			f.items = append(f.items, strings.TrimSpace(s))
		}
	}
	return nil
}

func (f flexText) first() string {
	if len(f.items) == 0 {
		return ""
	}
	return f.items[0]
}

// brands returns the items comma separated, the shape domain.MapOFF reads brands in. A search hit lists
// brand tags, which carry a language prefix ("xx:delhaize"); it is dropped.
func (f flexText) brands() string {
	names := make([]string, len(f.items))
	for i, item := range f.items {
		names[i] = languagePrefix.ReplaceAllString(item, "")
	}
	return strings.Join(names, ",")
}

// flexFloat reads a JSON number, a numeric string or null; anything else is "missing".
type flexFloat struct{ v *float64 }

func (f *flexFloat) UnmarshalJSON(b []byte) error {
	f.v = nil
	s := strings.TrimSpace(strings.Trim(strings.TrimSpace(string(b)), `"`))
	if s == "" || s == "null" {
		return nil
	}
	n, err := strconv.ParseFloat(s, 64)
	if err != nil || math.IsNaN(n) || math.IsInf(n, 0) {
		return nil
	}
	f.v = &n
	return nil
}
