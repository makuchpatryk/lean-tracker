// Package transport maps the generated OpenAPI sync routes to the sync use cases and maps domain
// errors to contract status and error codes (ARCHITECTURE AD5). The user always comes from the token.
package transport

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"time"

	"example.com/lean-tracker/apps/api/internal/gen/openapi"
	"example.com/lean-tracker/apps/api/internal/kernel/limits"
	"example.com/lean-tracker/apps/api/internal/kernel/requestuser"
	"example.com/lean-tracker/apps/api/internal/sync/internal/application"
	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
)

// Pusher applies a push batch; *application.Push implements it.
type Pusher interface {
	Execute(ctx context.Context, userID string, in application.PushInput) (application.PushResult, error)
}

// Puller returns a page of changes; *application.Pull implements it.
type Puller interface {
	Execute(ctx context.Context, userID string, cursor int64, entriesFrom *time.Time) (application.PullResult, error)
}

// EntryReader returns a page of diary entries; *application.Entries implements it.
type EntryReader interface {
	Execute(ctx context.Context, userID string, from, to time.Time, after string) (domain.EntryPage, error)
}

// Handler implements the sync routes of the generated strict server.
type Handler struct {
	push    Pusher
	pull    Puller
	entries EntryReader
}

// NewHandler returns a Handler calling the given use cases.
func NewHandler(push Pusher, pull Puller, entries EntryReader) *Handler {
	return &Handler{push: push, pull: pull, entries: entries}
}

// SyncPush is POST /v1/sync/push: 200 with the per-record result, 400 for a malformed record list or
// more than 500 records (FR-013), 409 over a per-user row cap, 429 over the push rate, 503 when the rate
// limiter cannot count (SEC1).
func (h *Handler) SyncPush(ctx context.Context, request openapi.SyncPushRequestObject) (openapi.SyncPushResponseObject, error) {
	userID, ok := requestuser.UserID(ctx)
	if !ok {
		return openapi.SyncPush401JSONResponse{UnauthorizedJSONResponse: unauthorized()}, nil
	}
	if request.Body == nil {
		return openapi.SyncPush400JSONResponse(validationBody("Request body is not valid.")), nil
	}
	in, err := pushInput(*request.Body)
	if err != nil {
		return openapi.SyncPush400JSONResponse(pushRefusal(err)), nil
	}
	result, err := h.push.Execute(ctx, userID, in)
	switch {
	case err == nil:
		body, err := pushResult(result)
		if err != nil {
			return openapi.SyncPush500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
		}
		return openapi.SyncPush200JSONResponse(body), nil
	case errors.Is(err, domain.ErrAccountGone):
		return openapi.SyncPush401JSONResponse{UnauthorizedJSONResponse: accountDeleted()}, nil
	case errors.Is(err, domain.ErrInvalidRequest):
		return openapi.SyncPush400JSONResponse(pushRefusal(errTooManyRecords)), nil
	case errors.Is(err, domain.ErrQuotaExceeded):
		return openapi.SyncPush409JSONResponse{Code: openapi.ErrorCodeQUOTAEXCEEDED, Message: "Too many rows stored for this account. Nothing in this push was saved."}, nil
	case errors.Is(err, domain.ErrRateLimited):
		return openapi.SyncPush429JSONResponse{Code: openapi.ErrorCodeRATELIMITED, Message: "Too many pushes. Try again in a minute."}, nil
	case errors.Is(err, domain.ErrRateLimiterUnavailable):
		slog.ErrorContext(ctx, "sync: rate limiter unavailable", "error", err)
		return openapi.SyncPush503JSONResponse{Code: openapi.ErrorCodeSERVICEUNAVAILABLE, Message: "Sync is not available right now. Try again later."}, nil
	default:
		return openapi.SyncPush500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
}

// SyncPull is GET /v1/sync/pull: 200 with a page of changes after the cursor.
func (h *Handler) SyncPull(ctx context.Context, request openapi.SyncPullRequestObject) (openapi.SyncPullResponseObject, error) {
	userID, ok := requestuser.UserID(ctx)
	if !ok {
		return openapi.SyncPull401JSONResponse{UnauthorizedJSONResponse: unauthorized()}, nil
	}
	if request.Params.Cursor < 0 {
		return openapi.SyncPull400JSONResponse(validationBody("cursor must not be negative.")), nil
	}
	var from *time.Time
	if request.Params.EntriesFrom != nil {
		day, err := time.Parse(time.DateOnly, *request.Params.EntriesFrom)
		if err != nil {
			return openapi.SyncPull400JSONResponse(validationBody("entries_from must be yyyy-MM-dd.")), nil
		}
		from = &day
	}
	result, err := h.pull.Execute(ctx, userID, request.Params.Cursor, from)
	if errors.Is(err, domain.ErrAccountGone) {
		return openapi.SyncPull401JSONResponse{UnauthorizedJSONResponse: accountDeleted()}, nil
	}
	if err != nil {
		return openapi.SyncPull500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
	changes, err := changesOf(result.Changes)
	if err != nil {
		return openapi.SyncPull500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
	return openapi.SyncPull200JSONResponse{
		Entries: changes.Entries, Products: changes.Products, Favorites: changes.Favorites,
		Recents: changes.Recents, Meals: changes.Meals, Settings: changes.Settings,
		NextCursor: result.NextCursor, HasMore: result.HasMore,
	}, nil
}

// SyncEntries is GET /v1/sync/entries: 200 with a page of the range, 400 for a bad range or keyset.
func (h *Handler) SyncEntries(ctx context.Context, request openapi.SyncEntriesRequestObject) (openapi.SyncEntriesResponseObject, error) {
	userID, ok := requestuser.UserID(ctx)
	if !ok {
		return openapi.SyncEntries401JSONResponse{UnauthorizedJSONResponse: unauthorized()}, nil
	}
	after := ""
	if request.Params.After != nil {
		after = *request.Params.After
	}
	from, errFrom := time.Parse(time.DateOnly, request.Params.From)
	to, errTo := time.Parse(time.DateOnly, request.Params.To)
	if err := errors.Join(errFrom, errTo); err != nil {
		return openapi.SyncEntries400JSONResponse(validationBody("from and to must be yyyy-MM-dd.")), nil
	}
	page, err := h.entries.Execute(ctx, userID, from, to, after)
	switch {
	case err == nil:
		body, err := entryPage(page)
		if err != nil {
			return openapi.SyncEntries500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
		}
		return openapi.SyncEntries200JSONResponse(body), nil
	case errors.Is(err, domain.ErrAccountGone):
		return openapi.SyncEntries401JSONResponse{UnauthorizedJSONResponse: accountDeleted()}, nil
	case errors.Is(err, domain.ErrInvalidRequest):
		return openapi.SyncEntries400JSONResponse(validationBody("from, to or after is not valid.")), nil
	default:
		return openapi.SyncEntries500JSONResponse{InternalErrorJSONResponse: internalError(ctx, err)}, nil
	}
}

var (
	errTooManyRecords = errors.New("too many records in one push")
	errMalformedBody  = errors.New("a record cannot be encoded")
)

// pushRefusal is the 400 body for a push the module refuses before or while it works.
func pushRefusal(err error) openapi.Error {
	if errors.Is(err, errTooManyRecords) {
		return validationBody(fmt.Sprintf("A push holds at most %d records.", limits.SyncPushMax))
	}
	return validationBody("Request body is not valid.")
}

// pushInput turns the typed arrays of the body into the raw JSON each store decodes. A list over 500
// records, or a batch over 500 in total, is refused here so no work starts.
func pushInput(body openapi.SyncPush) (application.PushInput, error) {
	in := application.PushInput{}
	add := func(c domain.Collection, n int, get func(int) any) error {
		if n > limits.SyncPushMax {
			return errTooManyRecords
		}
		for i := range n {
			raw, err := json.Marshal(get(i))
			if err != nil {
				return errMalformedBody
			}
			in[c] = append(in[c], raw)
		}
		return nil
	}
	steps := []struct {
		c   domain.Collection
		n   int
		get func(int) any
	}{
		{domain.Entries, len(deref(body.Entries)), func(i int) any { return (*body.Entries)[i] }},
		{domain.Products, len(deref(body.Products)), func(i int) any { return (*body.Products)[i] }},
		{domain.Favorites, len(deref(body.Favorites)), func(i int) any { return (*body.Favorites)[i] }},
		{domain.Recents, len(deref(body.Recents)), func(i int) any { return (*body.Recents)[i] }},
		{domain.Meals, len(deref(body.Meals)), func(i int) any { return (*body.Meals)[i] }},
	}
	for _, s := range steps {
		if err := add(s.c, s.n, s.get); err != nil {
			return nil, err
		}
	}
	if body.Settings != nil {
		if err := add(domain.Settings, 1, func(int) any { return *body.Settings }); err != nil {
			return nil, err
		}
	}
	if in.Total() > limits.SyncPushMax {
		return nil, errTooManyRecords
	}
	return in, nil
}

func deref[T any](p *[]T) []T {
	if p == nil {
		return nil
	}
	return *p
}

func pushResult(r application.PushResult) (openapi.SyncPushResult, error) {
	versions, err := changesOf(r.Versions)
	if err != nil {
		return openapi.SyncPushResult{}, err
	}
	rejected := make([]openapi.SyncRejection, 0, len(r.Rejected))
	for _, x := range r.Rejected {
		rejected = append(rejected, openapi.SyncRejection{
			Collection: openapi.SyncCollection(x.Collection), Key: x.Key, Code: openapi.SyncRejectionCode(x.Code),
		})
	}
	return openapi.SyncPushResult{Rejected: rejected, ServerVersions: versions}, nil
}

// changesOf decodes the contract JSON of each record into its typed array. The arrays are never null.
func changesOf(records map[domain.Collection][]domain.Record) (openapi.SyncChanges, error) {
	out := openapi.SyncChanges{
		Entries: []openapi.SyncEntry{}, Products: []openapi.SyncOwnProduct{},
		Favorites: []openapi.SyncFavorite{}, Recents: []openapi.SyncRecent{}, Meals: []openapi.SyncMeal{},
	}
	var err error
	if out.Entries, err = decodeAll(records[domain.Entries], out.Entries); err != nil {
		return openapi.SyncChanges{}, err
	}
	if out.Products, err = decodeAll(records[domain.Products], out.Products); err != nil {
		return openapi.SyncChanges{}, err
	}
	if out.Favorites, err = decodeAll(records[domain.Favorites], out.Favorites); err != nil {
		return openapi.SyncChanges{}, err
	}
	if out.Recents, err = decodeAll(records[domain.Recents], out.Recents); err != nil {
		return openapi.SyncChanges{}, err
	}
	if out.Meals, err = decodeAll(records[domain.Meals], out.Meals); err != nil {
		return openapi.SyncChanges{}, err
	}
	if settings := records[domain.Settings]; len(settings) > 0 {
		var s openapi.SyncSettings
		if err := json.Unmarshal(settings[len(settings)-1].Payload, &s); err != nil {
			return openapi.SyncChanges{}, fmt.Errorf("sync: decode settings: %w", err)
		}
		out.Settings = &s
	}
	return out, nil
}

func decodeAll[T any](records []domain.Record, into []T) ([]T, error) {
	for _, rec := range records {
		var item T
		if err := json.Unmarshal(rec.Payload, &item); err != nil {
			return nil, fmt.Errorf("sync: decode stored record %q: %w", rec.Key, err)
		}
		into = append(into, item)
	}
	return into, nil
}

func entryPage(p domain.EntryPage) (openapi.SyncEntryPage, error) {
	items, err := decodeAll(p.Items, make([]openapi.SyncEntry, 0, len(p.Items)))
	if err != nil {
		return openapi.SyncEntryPage{}, err
	}
	page := openapi.SyncEntryPage{Items: items, HasOlder: p.HasOlder}
	if p.NextAfter != "" {
		page.NextAfter = &p.NextAfter
	}
	return page, nil
}

// The app maps the codes to its own texts; these messages are for API clients and logs.
func validationBody(message string) openapi.Error {
	return openapi.Error{Code: openapi.ErrorCodeVALIDATIONERROR, Message: message}
}

// unauthorized is a defensive answer: the JWT middleware already rejects requests without a user.
func unauthorized() openapi.UnauthorizedJSONResponse {
	return openapi.UnauthorizedJSONResponse{Code: openapi.ErrorCodeUNAUTHORIZED, Message: "Sign in required."}
}

// accountDeleted is the 401 for a valid token of a user that no longer exists; the phone wipes its local
// data on this code (FR-016).
func accountDeleted() openapi.UnauthorizedJSONResponse {
	return openapi.UnauthorizedJSONResponse{Code: openapi.ErrorCodeACCOUNTDELETED, Message: "The account was deleted."}
}

// internalError logs the cause (never the request body) and returns a fixed body that leaks nothing.
func internalError(ctx context.Context, err error) openapi.InternalErrorJSONResponse {
	slog.ErrorContext(ctx, "sync: request failed", "error", err)
	return openapi.InternalErrorJSONResponse{Code: openapi.ErrorCodeINTERNALERROR, Message: "Unexpected error."}
}
