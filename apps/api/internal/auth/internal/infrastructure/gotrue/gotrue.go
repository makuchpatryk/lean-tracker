// Package gotrue is the adapter of Supabase Auth (GoTrue), the auth provider named "supabase" (AD19, AD22).
package gotrue

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"slices"
	"strings"
	"time"

	"github.com/google/uuid"

	"example.com/lean-tracker/apps/api/internal/auth/internal/application"
	"example.com/lean-tracker/apps/api/internal/auth/internal/domain"
)

const (
	requestTimeout   = 10 * time.Second
	responseMaxBytes = 1 << 20

	// callbackURL is the deep link of the app that the emails and the browser come back to (PRD D-72). The
	// provider must allow it (deploy.md, "App identifier").
	callbackURL = "io.github.makuchpatryk.leantracker://auth-callback"
)

// Client implements application.Provider with the GoTrue API at {baseURL}/auth/v1. The secret key goes only
// into the apikey header: with it GoTrue takes the address of the user from Sb-Forwarded-For. No key, email,
// password or token appears in an error.
type Client struct {
	baseURL   string
	secretKey string
	http      *http.Client
}

// New returns a client for the project at baseURL (no path).
func New(baseURL, secretKey string) *Client {
	return &Client{
		baseURL:   strings.TrimRight(baseURL, "/") + "/auth/v1",
		secretKey: secretKey,
		http:      &http.Client{Timeout: requestTimeout},
	}
}

var _ application.Provider = (*Client)(nil)

// call is one request to GoTrue.
type call struct {
	method, path string
	query        url.Values
	clientIP     string
	accessToken  string // of the user; empty for the public endpoints
	body         any
}

// linkBody carries the PKCE challenge of a flow that ends with a link.
type linkBody struct {
	Email               string `json:"email"`
	Password            string `json:"password,omitempty"`
	CodeChallenge       string `json:"code_challenge"`
	CodeChallengeMethod string `json:"code_challenge_method"`
}

const challengeMethod = "s256"

// redirectTo is the deep link with the state of the flow; GoTrue adds the code to it.
func redirectTo(link application.Link) string {
	return callbackURL + "?" + url.Values{"state": {link.State}}.Encode()
}

// SignUp implements application.Provider. For an email that is already registered GoTrue answers like for a
// new one, but with a user that has no identities.
func (c *Client) SignUp(ctx context.Context, clientIP string, credentials application.Credentials, link application.Link) (*domain.Session, error) {
	var answer struct {
		tokenResponse
		Identities *[]identity `json:"identities"` // of the user, when there is no session
	}
	err := c.do(ctx, call{
		method: http.MethodPost, path: "/signup", query: url.Values{"redirect_to": {redirectTo(link)}}, clientIP: clientIP,
		body: linkBody{Email: credentials.Email, Password: credentials.Password, CodeChallenge: link.Challenge, CodeChallengeMethod: challengeMethod},
	}, &answer)
	if err != nil {
		return nil, err
	}
	if answer.AccessToken != "" {
		session, err := answer.session()
		if err != nil {
			return nil, err
		}
		return &session, nil
	}
	if answer.Identities != nil && len(*answer.Identities) == 0 {
		return nil, domain.ErrEmailTaken
	}
	return nil, nil
}

// SignIn implements application.Provider.
func (c *Client) SignIn(ctx context.Context, clientIP string, credentials application.Credentials) (domain.Session, error) {
	return c.token(ctx, clientIP, "password", map[string]string{"email": credentials.Email, "password": credentials.Password})
}

// AuthorizeURL implements application.Provider. The browser opens it, so it holds no key.
func (c *Client) AuthorizeURL(provider domain.SocialProvider, link application.Link) string {
	return c.baseURL + "/authorize?" + url.Values{
		"provider":              {string(provider)},
		"redirect_to":           {redirectTo(link)},
		"code_challenge":        {link.Challenge},
		"code_challenge_method": {challengeMethod},
	}.Encode()
}

// Exchange implements application.Provider.
func (c *Client) Exchange(ctx context.Context, clientIP, code, verifier string) (domain.Session, error) {
	return c.token(ctx, clientIP, "pkce", map[string]string{"auth_code": code, "code_verifier": verifier})
}

// Refresh implements application.Provider.
func (c *Client) Refresh(ctx context.Context, clientIP, refreshToken string) (domain.Session, error) {
	return c.token(ctx, clientIP, "refresh_token", map[string]string{"refresh_token": refreshToken})
}

// SendReset implements application.Provider.
func (c *Client) SendReset(ctx context.Context, clientIP, email string, link application.Link) error {
	return c.do(ctx, call{
		method: http.MethodPost, path: "/recover", query: url.Values{"redirect_to": {redirectTo(link)}}, clientIP: clientIP,
		body: linkBody{Email: email, CodeChallenge: link.Challenge, CodeChallengeMethod: challengeMethod},
	}, nil)
}

// SetPassword implements application.Provider.
func (c *Client) SetPassword(ctx context.Context, clientIP, accessToken, password string) error {
	return c.do(ctx, call{
		method: http.MethodPut, path: "/user", clientIP: clientIP, accessToken: accessToken,
		body: map[string]string{"password": password},
	}, nil)
}

// SignOut implements application.Provider: only the session of this token ends.
func (c *Client) SignOut(ctx context.Context, clientIP, accessToken string) error {
	return c.do(ctx, call{
		method: http.MethodPost, path: "/logout", query: url.Values{"scope": {"local"}}, clientIP: clientIP, accessToken: accessToken,
	}, nil)
}

func (c *Client) token(ctx context.Context, clientIP, grant string, body map[string]string) (domain.Session, error) {
	var answer tokenResponse
	err := c.do(ctx, call{
		method: http.MethodPost, path: "/token", query: url.Values{"grant_type": {grant}}, clientIP: clientIP, body: body,
	}, &answer)
	if err != nil {
		return domain.Session{}, err
	}
	return answer.session()
}

// do sends one call and decodes a 2xx answer into out, when out is not nil.
func (c *Client) do(ctx context.Context, in call, out any) error {
	var body io.Reader = http.NoBody
	if in.body != nil {
		encoded, err := json.Marshal(in.body)
		if err != nil {
			return errors.New("gotrue: encode request")
		}
		body = bytes.NewReader(encoded)
	}
	target := c.baseURL + in.path
	if len(in.query) > 0 {
		target += "?" + in.query.Encode()
	}
	req, err := http.NewRequestWithContext(ctx, in.method, target, body)
	if err != nil {
		return errors.New("gotrue: build request")
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("apikey", c.secretKey)
	if in.clientIP != "" {
		req.Header.Set("Sb-Forwarded-For", in.clientIP)
	}
	if in.accessToken != "" {
		req.Header.Set("Authorization", "Bearer "+in.accessToken)
	}
	resp, err := c.http.Do(req)
	if err != nil {
		// *url.Error carries the URL, which holds the state of a flow; report only its cause.
		var urlErr *url.Error
		if errors.As(err, &urlErr) {
			err = urlErr.Err
		}
		return fmt.Errorf("%w: %w", domain.ErrUnavailable, err)
	}
	defer func() { _ = resp.Body.Close() }()
	answer, err := io.ReadAll(io.LimitReader(resp.Body, responseMaxBytes))
	if err != nil {
		return fmt.Errorf("%w: read answer: %w", domain.ErrUnavailable, err)
	}
	if resp.StatusCode < 200 || resp.StatusCode > 299 {
		return failure(resp.StatusCode, answer)
	}
	if out == nil {
		return nil
	}
	if err := json.Unmarshal(answer, out); err != nil {
		return fmt.Errorf("%w: answer is not the expected JSON", domain.ErrUnavailable) // the cause could echo a token
	}
	return nil
}

// codeErrors maps the error codes of GoTrue the app reacts to. The message text is never read (AD5).
var codeErrors = map[string]error{
	"invalid_credentials":        domain.ErrWrongCredentials,
	"email_not_confirmed":        domain.ErrEmailNotConfirmed,
	"user_already_exists":        domain.ErrEmailTaken,
	"email_exists":               domain.ErrEmailTaken,
	"flow_state_not_found":       domain.ErrCodeInvalid,
	"flow_state_expired":         domain.ErrCodeInvalid,
	"bad_code_verifier":          domain.ErrCodeInvalid,
	"refresh_token_not_found":    domain.ErrSessionEnded,
	"refresh_token_already_used": domain.ErrSessionEnded,
	"session_not_found":          domain.ErrSessionEnded,
	"session_expired":            domain.ErrSessionEnded,
	"user_not_found":             domain.ErrAccountGone,
}

// failure turns an error answer into a domain error that names the status and the error code only. A 4xx
// without an error code does not come from GoTrue itself but from the gateway in front of it (for example a
// wrong secret key), so it says nothing about the user or the session.
func failure(status int, body []byte) error {
	var answer struct {
		ErrorCode string `json:"error_code"`
	}
	_ = json.Unmarshal(body, &answer)
	kind, known := codeErrors[answer.ErrorCode]
	switch {
	case status == http.StatusTooManyRequests:
		kind = domain.ErrRateLimited
	case status >= 500 || answer.ErrorCode == "":
		kind = domain.ErrUnavailable
	case !known:
		kind = domain.ErrRejected
	}
	return fmt.Errorf("%w (gotrue status %d, code %q)", kind, status, answer.ErrorCode)
}

type identity struct {
	Provider string `json:"provider"`
}

// tokenResponse is the answer of the token endpoint, and of a sign-up without email confirmation.
type tokenResponse struct {
	AccessToken  string `json:"access_token"`
	RefreshToken string `json:"refresh_token"`
	ExpiresAt    int64  `json:"expires_at"` // seconds since the epoch
	User         struct {
		ID         string     `json:"id"`
		Email      string     `json:"email"`
		Identities []identity `json:"identities"`
	} `json:"user"`
}

// session checks the answer, which is untrusted until then.
func (r tokenResponse) session() (domain.Session, error) {
	id, err := uuid.Parse(r.User.ID)
	if err != nil || r.AccessToken == "" || r.RefreshToken == "" || r.ExpiresAt <= 0 {
		return domain.Session{}, fmt.Errorf("%w: answer has no complete session", domain.ErrUnavailable)
	}
	return domain.Session{
		AccessToken:  r.AccessToken,
		RefreshToken: r.RefreshToken,
		ExpiresAt:    time.Unix(r.ExpiresAt, 0).UTC(),
		UserID:       id.String(),
		Email:        r.User.Email,
		ReauthMethod: reauthMethod(r.User.Identities),
	}, nil
}

// reauthMethod prefers the password; an account without any known identity is asked for one too.
func reauthMethod(identities []identity) domain.ReauthMethod {
	has := func(provider string) bool { return slices.Contains(identities, identity{Provider: provider}) }
	switch {
	case has("email"):
		return domain.ReauthPassword
	case has("google"):
		return domain.ReauthGoogle
	case has("apple"):
		return domain.ReauthApple
	default:
		return domain.ReauthPassword
	}
}
