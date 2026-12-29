package domain

import (
	"errors"
	"fmt"
)

// RejectionCode is the reason a single record of a push was refused, named as in the contract's
// SyncRejectionCode.
type RejectionCode string

// Rejection codes.
const (
	CodeValidation       RejectionCode = "VALIDATION_ERROR"
	CodeDuplicateBarcode RejectionCode = "DUPLICATE_BARCODE"
	CodeForbidden        RejectionCode = "FORBIDDEN"
)

// Rejection is the error a store returns for a record it refuses; the rest of the batch goes on.
// Any other error from a store aborts the whole push.
type Rejection struct {
	Code   RejectionCode
	Reason string
}

func (r *Rejection) Error() string {
	return fmt.Sprintf("sync: record rejected (%s): %s", r.Code, r.Reason)
}

// Reject returns a *Rejection with the given code.
func Reject(code RejectionCode, reason string) error { return &Rejection{Code: code, Reason: reason} }

// RejectionOf returns the *Rejection inside err, if any.
func RejectionOf(err error) (*Rejection, bool) {
	var r *Rejection
	if errors.As(err, &r) {
		return r, true
	}
	return nil, false
}

// ErrAccountGone means the account of the user in the token is gone: it was deleted, for
// example on another phone. Transport maps it to 401 ACCOUNT_DELETED so the phone wipes its local data
// (FR-016).
var ErrAccountGone = errors.New("sync: account no longer exists")

// ErrInvalidRequest means the caller asked for something malformed (a bad range or keyset); transport
// maps it to 400 VALIDATION_ERROR.
var ErrInvalidRequest = errors.New("sync: invalid request")

// ErrQuotaExceeded means the push would take the user past the row cap of a collection (SEC1, limits.Sync*Max).
// Nothing of the push is stored; transport maps it to 409 QUOTA_EXCEEDED, which the phone treats as a failed
// push (it keeps its pending rows), not as a rejection of single records.
var ErrQuotaExceeded = errors.New("sync: per-user row limit reached")

// ErrRateLimited means the user pushed more often than limits.SyncPushPerMinute allows; transport maps it to
// 429 RATE_LIMITED.
var ErrRateLimited = errors.New("sync: too many pushes")

// ErrRateLimiterUnavailable means the rate limiter could not count, so the push is refused rather than let
// through unlimited (fail closed); transport maps it to 503 SERVICE_UNAVAILABLE and the phone retries later.
var ErrRateLimiterUnavailable = errors.New("sync: rate limiter unavailable")
