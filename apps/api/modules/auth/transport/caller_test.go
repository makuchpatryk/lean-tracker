package transport

import (
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestClientIPIsTheLastForwardedAddress(t *testing.T) {
	for _, tc := range []struct {
		name      string
		forwarded []string
		remote    string
		want      string
	}{
		{"one entry", []string{"203.0.113.7"}, "10.0.0.1:4711", "203.0.113.7"},
		{"made-up entries before it", []string{"1.1.1.1, 2.2.2.2, 203.0.113.7"}, "10.0.0.1:4711", "203.0.113.7"},
		{"a second header line", []string{"1.1.1.1", "203.0.113.7"}, "10.0.0.1:4711", "203.0.113.7"},
		{"no header", nil, "192.0.2.5:4711", "192.0.2.5"},
		{"last entry is no address", []string{"203.0.113.7, nonsense"}, "192.0.2.5:4711", "192.0.2.5"},
		{"IPv6", []string{"2001:DB8::1"}, "10.0.0.1:4711", "2001:db8::1"},
		{"IPv6 peer", nil, "[2001:db8::2]:4711", "2001:db8::2"},
		{"no address at all", nil, "", ""},
	} {
		t.Run(tc.name, func(t *testing.T) {
			r := httptest.NewRequestWithContext(t.Context(), http.MethodPost, "/v1/auth/sign-in", nil)
			r.RemoteAddr = tc.remote
			for _, line := range tc.forwarded {
				r.Header.Add("X-Forwarded-For", line)
			}

			if got := clientIP(r); got != tc.want {
				t.Errorf("clientIP() = %q, want %q", got, tc.want)
			}
		})
	}
}
