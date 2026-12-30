package observability

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"runtime/debug"
	"strings"
	"time"

	"example.com/lean-tracker/apps/api/kernel/requestuser"
)

// Middleware is the outermost layer of the API. It puts the trace of the request into the context, where the
// handler of NewHandler finds it, turns a panic into onPanic's answer and an ERROR line with the stack, and
// writes one access log per request. The log has the route from route (the pattern, never the URL: a URL holds
// search words and barcodes), and never a header or a body.
//
// A panic after the headers were sent is only logged: the answer cannot be changed any more.
// http.ErrAbortHandler keeps its meaning and goes on to the server, which drops the connection.
func Middleware(route func(*http.Request) string, onPanic http.HandlerFunc, next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		start := time.Now()
		r = r.WithContext(context.WithValue(r.Context(), requestInfoKey{}, newRequestInfo(r.Header)))
		recorder := &statusRecorder{ResponseWriter: w}
		defer func() {
			cause := recover()
			if isAbort(cause) {
				logRequest(r, route(r), recorder.status, time.Since(start))
				panic(cause)
			}
			if cause != nil {
				slog.ErrorContext(r.Context(), "panic recovered", "panic", fmt.Sprint(cause), "stack", string(debug.Stack()))
				if recorder.status == 0 {
					onPanic(recorder, r)
				}
			}
			if recorder.status == 0 {
				recorder.status = http.StatusOK // the server sends 200 for a handler that wrote nothing
			}
			logRequest(r, route(r), recorder.status, time.Since(start))
		}()
		next.ServeHTTP(recorder, r)
	})
}

// RecordUser copies the user id that the JWT gate put into the context to the data of the request, so the access
// log and every later line carry it. It runs right behind the gate.
func RecordUser(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if info, ok := requestInfoOf(r.Context()); ok {
			info.userID, _ = requestuser.UserID(r.Context())
		}
		next.ServeHTTP(w, r)
	})
}

// logRequest writes the access log; the handler adds the trace and the user. A status of 0 means that the
// request was aborted before an answer.
func logRequest(r *http.Request, route string, status int, duration time.Duration) {
	level := slog.LevelInfo
	if status >= http.StatusInternalServerError {
		level = slog.LevelError
	}
	slog.LogAttrs(r.Context(), level, "request",
		slog.String("method", r.Method),
		slog.String("route", route),
		slog.Int("status", status),
		slog.Int64("duration_ms", duration.Milliseconds()),
	)
}

func isAbort(cause any) bool {
	err, ok := cause.(error)
	return ok && errors.Is(err, http.ErrAbortHandler)
}

// newRequestInfo takes the trace ID Cloud Run put into the headers, or makes one up (local runs).
func newRequestInfo(header http.Header) *requestInfo {
	if traceID, ok := traceIDFrom(header); ok {
		return &requestInfo{traceID: traceID, fromCloud: true}
	}
	var random [16]byte
	_, _ = rand.Read(random[:]) // never fails (crypto/rand)
	return &requestInfo{traceID: hex.EncodeToString(random[:])}
}

// traceIDFrom reads `traceparent` (version-trace-parent-flags) or `X-Cloud-Trace-Context` (trace/span;o=1).
func traceIDFrom(header http.Header) (string, bool) {
	if parts := strings.Split(header.Get("traceparent"), "-"); len(parts) >= 4 && isTraceID(parts[1]) {
		return strings.ToLower(parts[1]), true
	}
	traceID, _, _ := strings.Cut(header.Get("X-Cloud-Trace-Context"), "/")
	return strings.ToLower(traceID), isTraceID(traceID)
}

// isTraceID reports whether raw is 32 hex characters and not all zeros. The header is untrusted: without the
// check any text of the client would land in the log.
func isTraceID(raw string) bool {
	_, err := hex.DecodeString(raw)
	return err == nil && len(raw) == 32 && strings.Trim(raw, "0") != ""
}

// statusRecorder remembers the status sent to the client; 0 until the headers are sent.
type statusRecorder struct {
	http.ResponseWriter
	status int
}

// WriteHeader implements http.ResponseWriter. A 1xx answer is not the final one.
func (r *statusRecorder) WriteHeader(status int) {
	if r.status == 0 && status >= http.StatusOK {
		r.status = status
	}
	r.ResponseWriter.WriteHeader(status)
}

// Write implements http.ResponseWriter; without a WriteHeader before it, it sends 200.
func (r *statusRecorder) Write(body []byte) (int, error) {
	if r.status == 0 {
		r.status = http.StatusOK
	}
	return r.ResponseWriter.Write(body)
}

// Unwrap lets http.ResponseController reach the server's writer.
func (r *statusRecorder) Unwrap() http.ResponseWriter { return r.ResponseWriter }
