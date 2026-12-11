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

// ErrInvalidRequest means the caller asked for something malformed (a bad range or keyset); transport
// maps it to 400 VALIDATION_ERROR.
var ErrInvalidRequest = errors.New("sync: invalid request")
