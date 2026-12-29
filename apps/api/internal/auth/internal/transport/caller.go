package transport

import (
	"context"
	"net"
	"net/http"
	"net/netip"
	"strings"
)

type callerKey struct{}

// caller is what the auth handlers need from the request besides the body.
type caller struct {
	ip    string // address of the phone, empty when unknown
	token string // its access token, already verified by the JWT gate on the routes that need one
}

func callerOf(ctx context.Context) caller {
	c, _ := ctx.Value(callerKey{}).(caller)
	return c
}

// WithCaller puts the address and the access token of an auth request into its context, because the generated
// server passes handlers no request, and keeps the answers, which hold tokens, out of every cache.
func WithCaller(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if !strings.HasPrefix(r.URL.Path, "/v1/auth/") {
			next.ServeHTTP(w, r)
			return
		}
		w.Header().Set("Cache-Control", "no-store")
		c := caller{ip: clientIP(r), token: bearerToken(r)}
		next.ServeHTTP(w, r.WithContext(context.WithValue(r.Context(), callerKey{}, c)))
	})
}

// clientIP is the last entry of X-Forwarded-For: Cloud Run appends the address it saw, and everything before
// it comes from the client and can be made up. Without the header (local runs) it is the peer address.
func clientIP(r *http.Request) string {
	if forwarded := r.Header.Values("X-Forwarded-For"); len(forwarded) > 0 {
		entries := strings.Split(forwarded[len(forwarded)-1], ",")
		if ip, ok := parseIP(entries[len(entries)-1]); ok {
			return ip
		}
	}
	host, _, err := net.SplitHostPort(r.RemoteAddr)
	if err != nil {
		return ""
	}
	ip, _ := parseIP(host)
	return ip
}

func parseIP(raw string) (string, bool) {
	ip, err := netip.ParseAddr(strings.TrimSpace(raw))
	if err != nil {
		return "", false
	}
	return ip.Unmap().WithZone("").String(), true
}

func bearerToken(r *http.Request) string {
	scheme, token, found := strings.Cut(r.Header.Get("Authorization"), " ")
	if !found || !strings.EqualFold(scheme, "Bearer") {
		return ""
	}
	return strings.TrimSpace(token)
}
