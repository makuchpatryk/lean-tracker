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
	"time"

	"example.com/lean-tracker/apps/api/internal/gen/openapi"
	"example.com/lean-tracker/apps/api/internal/kernel/requestuser"
	"example.com/lean-tracker/apps/api/internal/sync/internal/application"
	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
	"example.com/lean-tracker/apps/api/internal/sync/internal/transport"
)

const me = "00000000-0000-4000-8000-000000000001"

type fakePush struct {
	in     application.PushInput
	calls  int
	result application.PushResult
	err    error
}

func (f *fakePush) Execute(_ context.Context, _ string, in application.PushInput) (application.PushResult, error) {
	f.calls++
	f.in = in
	return f.result, f.err
}

type fakePull struct {
	cursor int64
	from   *time.Time
	calls  int
	result application.PullResult
	err    error
}

func (f *fakePull) Execute(_ context.Context, _ string, cursor int64, from *time.Time) (application.PullResult, error) {
	f.calls++
	f.cursor, f.from = cursor, from
	return f.result, f.err
}

type fakeEntries struct {
	from, to time.Time
	after    string
	page     domain.EntryPage
	err      error
}

func (f *fakeEntries) Execute(_ context.Context, _ string, from, to time.Time, after string) (domain.EntryPage, error) {
	f.from, f.to, f.after = from, to, after
	return f.page, f.err
}

// notUnderTest holds a nil interface for every route this package does not test.
type notUnderTest struct{ openapi.StrictServerInterface }

type testAPI struct {
	*transport.Handler
	notUnderTest
}

type env struct {
	srv     http.Handler
	push    *fakePush
	pull    *fakePull
	entries *fakeEntries
}

// newEnv serves the generated strict handler. A request with the X-Test-User header gets that user id
// in its context, as the JWT middleware would set it; one without gets none.
func newEnv() *env {
	e := &env{push: &fakePush{}, pull: &fakePull{}, entries: &fakeEntries{}}
	h := transport.NewHandler(e.push, e.pull, e.entries)
	mux := http.NewServeMux()
	openapi.HandlerWithOptions(openapi.NewStrictHandler(testAPI{Handler: h}, nil), openapi.StdHTTPServerOptions{BaseRouter: mux})
	e.srv = http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if user := r.Header.Get("X-Test-User"); user != "" {
			r = r.WithContext(requestuser.WithUserID(r.Context(), user))
		}
		mux.ServeHTTP(w, r)
	})
	return e
}

func (e *env) do(t *testing.T, method, path, body, user string) *httptest.ResponseRecorder {
	t.Helper()
	req := httptest.NewRequestWithContext(t.Context(), method, path, strings.NewReader(body))
	req.Header.Set("Content-Type", "application/json")
	if user != "" {
		req.Header.Set("X-Test-User", user)
	}
	rec := httptest.NewRecorder()
	e.srv.ServeHTTP(rec, req)
	return rec
}

func decodeBody[T any](t *testing.T, rec *httptest.ResponseRecorder) T {
	t.Helper()
	var v T
	if err := json.Unmarshal(rec.Body.Bytes(), &v); err != nil {
		t.Fatalf("decode %q: %v", rec.Body.String(), err)
	}
	return v
}

func entryRecord(key string) domain.Record {
	return domain.Record{Key: key, Payload: json.RawMessage(fmt.Sprintf(`{"id":"%s","entry_date":"2026-12-10","meal":"lunch","product_name":"Oats","source":"off","base_unit":"g","kcal_per_100":370,"protein_per_100":13,"fat_per_100":7,"carbs_per_100":60,"quantity":80,"unit":"g","updated_at":"2026-12-10T12:00:00Z"}`, key))}
}

const (
	id1 = "10000000-0000-4000-8000-000000000001"
	id2 = "10000000-0000-4000-8000-000000000002"
)

func TestEveryRouteWithoutUserIs401(t *testing.T) {
	e := newEnv()
	for _, tc := range []struct{ method, path, body string }{
		{http.MethodPost, "/v1/sync/push", `{}`},
		{http.MethodGet, "/v1/sync/pull?cursor=0", ""},
		{http.MethodGet, "/v1/sync/entries?from=2026-12-01&to=2026-12-02", ""},
	} {
		if rec := e.do(t, tc.method, tc.path, tc.body, ""); rec.Code != http.StatusUnauthorized {
			t.Errorf("%s %s: status = %d, want 401", tc.method, tc.path, rec.Code)
		}
	}
	if e.push.calls != 0 || e.pull.calls != 0 {
		t.Error("a use case ran without a user")
	}
}

func TestPushPassesEachCollectionAsRawJSONToTheUseCase(t *testing.T) {
	e := newEnv()
	body := `{"entries":[{"id":"` + id1 + `","entry_date":"2026-12-10","meal":"lunch","product_name":"Oats","source":"off","base_unit":"g","kcal_per_100":1,"protein_per_100":1,"fat_per_100":1,"carbs_per_100":1,"quantity":80,"unit":"g","updated_at":"2026-12-10T12:00:00Z"}],
"favorites":[{"id":"` + id2 + `","product_key":"off:5900000000000","product_snapshot":{"name":"Skyr"},"updated_at":"2026-12-10T12:00:00Z"}],
"settings":{"goal_kcal":2000,"goal_protein_g":100,"goal_fat_g":60,"goal_carbs_g":250,"updated_at":"2026-12-10T12:00:00Z"}}`

	rec := e.do(t, http.MethodPost, "/v1/sync/push", body, me)

	if rec.Code != http.StatusOK {
		t.Fatalf("status = %d: %s", rec.Code, rec.Body.String())
	}
	in := e.push.in
	if len(in[domain.Entries]) != 1 || len(in[domain.Favorites]) != 1 || len(in[domain.Settings]) != 1 || len(in[domain.Products]) != 0 || len(in[domain.Recents]) != 0 {
		t.Fatalf("input = %v", in)
	}
	var entry map[string]any
	_ = json.Unmarshal(in[domain.Entries][0], &entry)
	if entry["id"] != id1 || entry["entry_date"] != "2026-12-10" || entry["quantity"] != 80.0 {
		t.Fatalf("entry JSON = %v", entry)
	}
}

func TestPushMapsRejectionsAndServerVersions(t *testing.T) {
	e := newEnv()
	e.push.result = application.PushResult{
		Rejected: []application.Refusal{
			{Collection: domain.Products, Key: id1, Code: domain.CodeDuplicateBarcode},
			{Collection: domain.Entries, Key: id2, Code: domain.CodeForbidden},
			{Collection: domain.Favorites, Key: "off:1", Code: domain.CodeValidation},
		},
		Versions: map[domain.Collection][]domain.Record{
			domain.Entries:  {entryRecord(id1)},
			domain.Settings: {{Key: domain.SettingsKey, Payload: json.RawMessage(`{"goal_kcal":2100,"goal_protein_g":1,"goal_fat_g":1,"goal_carbs_g":1,"updated_at":"2026-12-10T12:00:00Z"}`)}},
		},
	}

	rec := e.do(t, http.MethodPost, "/v1/sync/push", `{}`, me)

	got := decodeBody[openapi.SyncPushResult](t, rec)
	if len(got.Rejected) != 3 || got.Rejected[0].Code != openapi.SyncRejectionCodeDUPLICATEBARCODE ||
		got.Rejected[1].Code != openapi.SyncRejectionCodeFORBIDDEN || got.Rejected[2].Collection != openapi.SyncCollection("favorites") {
		t.Fatalf("rejected = %+v", got.Rejected)
	}
	if len(got.ServerVersions.Entries) != 1 || got.ServerVersions.Entries[0].Id.String() != id1 || got.ServerVersions.Settings == nil || got.ServerVersions.Settings.GoalKcal != 2100 {
		t.Fatalf("versions = %+v", got.ServerVersions)
	}
}

func TestPushAnswersEmptyArraysNotNulls(t *testing.T) {
	e := newEnv()

	rec := e.do(t, http.MethodPost, "/v1/sync/push", `{}`, me)

	var raw map[string]json.RawMessage
	_ = json.Unmarshal(rec.Body.Bytes(), &raw)
	var versions map[string]json.RawMessage
	_ = json.Unmarshal(raw["server_versions"], &versions)
	if string(raw["rejected"]) != "[]" || string(versions["entries"]) != "[]" || string(versions["recents"]) != "[]" {
		t.Fatalf("body = %s", rec.Body.String())
	}
}

func TestPushOfMoreThan500RecordsIs400WithoutCallingTheUseCase(t *testing.T) {
	e := newEnv()
	item := `{"product_key":"off:5900000000000","product_snapshot":{},"last_quantity":1,"last_unit":"g","last_used_at":"2026-12-10T12:00:00Z"}`
	items := strings.Repeat(item+",", 500) + item
	body := `{"recents":[` + items + `]}`

	rec := e.do(t, http.MethodPost, "/v1/sync/push", body, me)

	if rec.Code != http.StatusBadRequest || e.push.calls != 0 {
		t.Fatalf("status = %d calls = %d", rec.Code, e.push.calls)
	}
	if got := decodeBody[openapi.Error](t, rec); got.Code != openapi.ErrorCodeVALIDATIONERROR {
		t.Fatalf("code = %s", got.Code)
	}
}

func TestPushOf500RecordsAcrossCollectionsIsPassedOn(t *testing.T) {
	e := newEnv()
	recent := `{"product_key":"off:5900000000000","product_snapshot":{},"last_quantity":1,"last_unit":"g","last_used_at":"2026-12-10T12:00:00Z"}`
	body := `{"recents":[` + strings.Repeat(recent+",", 499) + recent + `]}`

	rec := e.do(t, http.MethodPost, "/v1/sync/push", body, me)

	if rec.Code != http.StatusOK || len(e.push.in[domain.Recents]) != 500 {
		t.Fatalf("status = %d records = %d", rec.Code, len(e.push.in[domain.Recents]))
	}
}

func TestPushOfMoreThan500RecordsInTotalIs400(t *testing.T) {
	e := newEnv()
	recent := `{"product_key":"off:5900000000000","product_snapshot":{},"last_quantity":1,"last_unit":"g","last_used_at":"2026-12-10T12:00:00Z"}`
	fav := `{"id":"` + id1 + `","product_key":"off:5900000000000","product_snapshot":{},"updated_at":"2026-12-10T12:00:00Z"}`
	body := `{"recents":[` + strings.Repeat(recent+",", 299) + recent + `],"favorites":[` + strings.Repeat(fav+",", 200) + fav + `]}`

	rec := e.do(t, http.MethodPost, "/v1/sync/push", body, me)

	if rec.Code != http.StatusBadRequest || e.push.calls != 0 {
		t.Fatalf("status = %d calls = %d", rec.Code, e.push.calls)
	}
}

func TestPushUseCaseInvalidRequestIs400AndOtherErrorsAre500WithoutLeak(t *testing.T) {
	e := newEnv()
	e.push.err = domain.ErrInvalidRequest
	if rec := e.do(t, http.MethodPost, "/v1/sync/push", `{}`, me); rec.Code != http.StatusBadRequest {
		t.Errorf("invalid request: status = %d, want 400", rec.Code)
	}

	e.push.err = errors.New("pq: connection to 10.0.0.5 refused")
	rec := e.do(t, http.MethodPost, "/v1/sync/push", `{}`, me)

	if rec.Code != http.StatusInternalServerError || strings.Contains(rec.Body.String(), "10.0.0.5") {
		t.Fatalf("status = %d body = %s", rec.Code, rec.Body.String())
	}
	if got := decodeBody[openapi.Error](t, rec); got.Code != openapi.ErrorCodeINTERNALERROR {
		t.Fatalf("code = %s", got.Code)
	}
}

func TestPushMapsQuotaRateLimitAndLimiterErrorsToTheirStatusesAndCodes(t *testing.T) {
	for _, tc := range []struct {
		name string
		err  error
		code int
		want openapi.ErrorCode
	}{
		{"quota", fmt.Errorf("%w: entries", domain.ErrQuotaExceeded), http.StatusConflict, openapi.ErrorCodeQUOTAEXCEEDED},
		{"rate limit", domain.ErrRateLimited, http.StatusTooManyRequests, openapi.ErrorCodeRATELIMITED},
		{"limiter down", fmt.Errorf("%w: dial tcp 10.0.0.9:6379", domain.ErrRateLimiterUnavailable), http.StatusServiceUnavailable, openapi.ErrorCodeSERVICEUNAVAILABLE},
	} {
		t.Run(tc.name, func(t *testing.T) {
			e := newEnv()
			e.push.err = tc.err

			rec := e.do(t, http.MethodPost, "/v1/sync/push", `{}`, me)

			if rec.Code != tc.code || decodeBody[openapi.Error](t, rec).Code != tc.want {
				t.Fatalf("status = %d body = %s; want %d %s", rec.Code, rec.Body.String(), tc.code, tc.want)
			}
			if strings.Contains(rec.Body.String(), "10.0.0.9") {
				t.Fatalf("the body leaks the cause: %s", rec.Body.String())
			}
		})
	}
}

func TestPullPassesCursorAndEntriesFromAndMapsThePage(t *testing.T) {
	e := newEnv()
	e.pull.result = application.PullResult{
		Changes:    map[domain.Collection][]domain.Record{domain.Entries: {entryRecord(id1)}},
		NextCursor: 42, HasMore: true,
	}

	rec := e.do(t, http.MethodGet, "/v1/sync/pull?cursor=7&entries_from=2026-12-04", "", me)

	if rec.Code != http.StatusOK || e.pull.cursor != 7 || e.pull.from == nil || e.pull.from.Format(time.DateOnly) != "2026-12-04" {
		t.Fatalf("status=%d cursor=%d from=%v", rec.Code, e.pull.cursor, e.pull.from)
	}
	got := decodeBody[openapi.SyncPullResult](t, rec)
	if got.NextCursor != 42 || !got.HasMore || len(got.Entries) != 1 {
		t.Fatalf("page = %+v", got)
	}
}

func TestPullWithoutEntriesFromPassesNil(t *testing.T) {
	e := newEnv()

	e.do(t, http.MethodGet, "/v1/sync/pull?cursor=0", "", me)

	if e.pull.from != nil {
		t.Fatalf("from = %v; want nil", e.pull.from)
	}
}

func TestPullEmptyPageHasEmptyArraysAndNoSettings(t *testing.T) {
	e := newEnv()

	rec := e.do(t, http.MethodGet, "/v1/sync/pull?cursor=0", "", me)

	var raw map[string]json.RawMessage
	_ = json.Unmarshal(rec.Body.Bytes(), &raw)
	if string(raw["entries"]) != "[]" || string(raw["products"]) != "[]" || string(raw["favorites"]) != "[]" || string(raw["recents"]) != "[]" {
		t.Fatalf("body = %s", rec.Body.String())
	}
	if _, has := raw["settings"]; has {
		t.Fatalf("settings must be absent: %s", rec.Body.String())
	}
}

func TestPullRejectsNegativeAndMalformedCursor(t *testing.T) {
	e := newEnv()
	for _, q := range []string{"cursor=-1", "cursor=abc", "", "cursor=0&entries_from=yesterday"} {
		if rec := e.do(t, http.MethodGet, "/v1/sync/pull?"+q, "", me); rec.Code != http.StatusBadRequest {
			t.Errorf("query %q: status = %d, want 400", q, rec.Code)
		}
	}
	if e.pull.calls != 0 {
		t.Error("the use case ran for an invalid request")
	}
}

func TestPullFailureIs500WithoutLeak(t *testing.T) {
	e := newEnv()
	e.pull.err = errors.New("secret internals")

	rec := e.do(t, http.MethodGet, "/v1/sync/pull?cursor=0", "", me)

	if rec.Code != http.StatusInternalServerError || strings.Contains(rec.Body.String(), "secret") {
		t.Fatalf("status = %d body = %s", rec.Code, rec.Body.String())
	}
}

func TestEntriesPassesRangeAndKeysetAndMapsThePage(t *testing.T) {
	e := newEnv()
	e.entries.page = domain.EntryPage{Items: []domain.Record{entryRecord(id1), entryRecord(id2)}, NextAfter: "2026-12-02|" + id2, HasOlder: true}

	rec := e.do(t, http.MethodGet, "/v1/sync/entries?from=2026-12-01&to=2026-12-03&after=k1", "", me)

	if rec.Code != http.StatusOK || e.entries.after != "k1" || e.entries.from.Format(time.DateOnly) != "2026-12-01" || e.entries.to.Format(time.DateOnly) != "2026-12-03" {
		t.Fatalf("status=%d seen=%+v", rec.Code, e.entries)
	}
	got := decodeBody[openapi.SyncEntryPage](t, rec)
	if len(got.Items) != 2 || !got.HasOlder || got.NextAfter == nil || *got.NextAfter != "2026-12-02|"+id2 {
		t.Fatalf("page = %+v", got)
	}
}

func TestEntriesLastPageOmitsNextAfterAndSendsEmptyItems(t *testing.T) {
	e := newEnv()

	rec := e.do(t, http.MethodGet, "/v1/sync/entries?from=2026-12-01&to=2026-12-03", "", me)

	var raw map[string]json.RawMessage
	_ = json.Unmarshal(rec.Body.Bytes(), &raw)
	if _, has := raw["next_after"]; has || string(raw["items"]) != "[]" || string(raw["has_older"]) != "false" {
		t.Fatalf("body = %s", rec.Body.String())
	}
}

func TestEntriesInvalidRequestFromTheUseCaseIs400(t *testing.T) {
	e := newEnv()
	e.entries.err = domain.ErrInvalidRequest

	rec := e.do(t, http.MethodGet, "/v1/sync/entries?from=2026-12-03&to=2026-12-01", "", me)

	if rec.Code != http.StatusBadRequest {
		t.Fatalf("status = %d", rec.Code)
	}
	if got := decodeBody[openapi.Error](t, rec); got.Code != openapi.ErrorCodeVALIDATIONERROR {
		t.Fatalf("code = %s", got.Code)
	}
}

func TestEntriesRejectsMissingOrMalformedDates(t *testing.T) {
	e := newEnv()
	for _, q := range []string{"from=2026-12-01", "to=2026-12-01", "from=x&to=y"} {
		if rec := e.do(t, http.MethodGet, "/v1/sync/entries?"+q, "", me); rec.Code != http.StatusBadRequest {
			t.Errorf("query %q: status = %d, want 400", q, rec.Code)
		}
	}
}

func TestPullRejectsEntriesFromThatIsNotADate(t *testing.T) {
	e := newEnv()

	rec := e.do(t, http.MethodGet, "/v1/sync/pull?cursor=0&entries_from=2026-12-04T00:00:00", "", me)

	if rec.Code != http.StatusBadRequest || e.pull.calls != 0 {
		t.Fatalf("status = %d calls = %d", rec.Code, e.pull.calls)
	}
}

func TestEntriesRejectsDatesWithATime(t *testing.T) {
	e := newEnv()

	rec := e.do(t, http.MethodGet, "/v1/sync/entries?from=2026-12-01T00:00:00&to=2026-12-03", "", me)

	if rec.Code != http.StatusBadRequest {
		t.Fatalf("status = %d", rec.Code)
	}
}

func TestDeletedAccountIs401AccountDeletedOnEveryRoute(t *testing.T) {
	e := newEnv()
	e.push.err, e.pull.err, e.entries.err = domain.ErrAccountGone, domain.ErrAccountGone, domain.ErrAccountGone
	for _, tc := range []struct{ method, path, body string }{
		{http.MethodPost, "/v1/sync/push", `{}`},
		{http.MethodGet, "/v1/sync/pull?cursor=0", ""},
		{http.MethodGet, "/v1/sync/entries?from=2026-12-01&to=2026-12-02", ""},
	} {
		rec := e.do(t, tc.method, tc.path, tc.body, me)

		if rec.Code != http.StatusUnauthorized {
			t.Errorf("%s %s: status = %d, want 401", tc.method, tc.path, rec.Code)
		}
		if got := decodeBody[openapi.Error](t, rec); got.Code != openapi.ErrorCodeACCOUNTDELETED {
			t.Errorf("%s %s: code = %s, want ACCOUNT_DELETED", tc.method, tc.path, got.Code)
		}
	}
}
