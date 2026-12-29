// Package domain holds the session, the sign-in flows and the errors of the auth module.
package domain

import "time"

// Session is what a signed-in phone keeps. The API never stores or logs it.
type Session struct {
	AccessToken  string
	RefreshToken string
	ExpiresAt    time.Time // of the access token
	UserID       string    // a UUID
	Email        string    // empty when the provider has none
	ReauthMethod ReauthMethod
}

// ReauthMethod is how the user proves who they are again before the account is deleted (FR-016).
type ReauthMethod string

// The ways to re-authenticate.
const (
	ReauthPassword ReauthMethod = "password"
	ReauthGoogle   ReauthMethod = "google"
	ReauthApple    ReauthMethod = "apple"
)

// SocialProvider is an identity provider of a browser sign-in (FR-001).
type SocialProvider string

// The social providers.
const (
	Google SocialProvider = "google"
	Apple  SocialProvider = "apple"
)

// Flow is what a sign-in link was started for; the phone chooses the next screen from it.
type Flow string

// The flows of a sign-in link.
const (
	FlowSignIn   Flow = "signin"
	FlowSignUp   Flow = "signup"
	FlowRecovery Flow = "recovery" // the user must set a new password next
	FlowReauth   Flow = "reauth"
)

// PendingSignIn is a started flow that waits for its link to come back. It works once, for a short time and
// only for the phone that started it.
type PendingSignIn struct {
	Verifier   string // the PKCE code verifier; it never leaves the API
	Flow       Flow
	DeviceHash string // SHA-256 of the phone's device key
}
