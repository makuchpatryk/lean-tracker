package domain

import "errors"

// Errors of the auth use cases. Transport maps each to a contract code (AD5); the messages hold no email,
// password or token.
var (
	// ErrWrongCredentials means email and password do not match an account.
	ErrWrongCredentials = errors.New("auth: wrong credentials")
	// ErrEmailNotConfirmed means the account exists and its email is not confirmed yet.
	ErrEmailNotConfirmed = errors.New("auth: email not confirmed")
	// ErrEmailTaken means a sign-up found an account with this email.
	ErrEmailTaken = errors.New("auth: email already registered")
	// ErrCodeInvalid means a sign-in link is used, expired or was started on another phone.
	ErrCodeInvalid = errors.New("auth: sign-in link is not valid")
	// ErrSessionEnded means the provider refused the session for good: the phone signs out.
	ErrSessionEnded = errors.New("auth: session ended")
	// ErrAccountGone means the user of the session no longer exists at the provider (FR-016).
	ErrAccountGone = errors.New("auth: account no longer exists")
	// ErrRateLimited means too many attempts, by our count or the provider's.
	ErrRateLimited = errors.New("auth: too many attempts")
	// ErrRejected means the provider refused a value for another reason, for example a weak password.
	ErrRejected = errors.New("auth: refused by the provider")
	// ErrUnavailable means the provider or the store of started flows did not answer. It says nothing about the
	// session, so the phone keeps it.
	ErrUnavailable = errors.New("auth: provider unavailable")
)
