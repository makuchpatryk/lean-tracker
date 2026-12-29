// Package domain holds the errors of the account module (ARCHITECTURE AD5).
package domain

import (
	"errors"
	"time"
)

// ReauthWindow is how recent a sign-in must be for the account to be deleted (FR-016, SEC3): the token's
// sign-in time may be at most this old.
const ReauthWindow = 10 * time.Minute

// ErrReauthRequired means the token does not come from a sign-in of the last ReauthWindow, or carries no
// sign-in time at all. Nothing was deleted. Transport maps it to 403 REAUTH_REQUIRED; the phone asks for the
// password again and repeats the call.
var ErrReauthRequired = errors.New("account: a recent sign-in is required")

// ErrAuthDeleteFailed means the user's rows are gone but the Auth user could not be deleted. The caller
// repeats the request: a repeat finds no rows and tries Auth again (FR-016). Transport maps it to 502
// ACCOUNT_DELETE_FAILED.
var ErrAuthDeleteFailed = errors.New("account: deleting the Auth user failed")
