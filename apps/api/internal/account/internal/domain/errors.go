// Package domain holds the errors of the account module (ARCHITECTURE AD5).
package domain

import "errors"

// ErrAuthDeleteFailed means the user's rows are gone but the Auth user could not be deleted. The caller
// repeats the request: a repeat finds no rows and tries Auth again (FR-016). Transport maps it to 502
// ACCOUNT_DELETE_FAILED.
var ErrAuthDeleteFailed = errors.New("account: deleting the Auth user failed")
