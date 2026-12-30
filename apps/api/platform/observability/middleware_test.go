package observability

import (
	"bytes"
	"errors"
	"io"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"example.com/lean-tracker/apps/api/kernel/requestuser"
)

const testRoute = "GET /v1/things/{id}"

// captureLog sends the default logger, which the middleware and the modules use, to a buffer for one test.
func captureLog(t *testing.T) *bytes.Buffer {
	t.Helper()
	var out bytes.Buffer
	previous := slog.Default()
	slog.SetDefault(slog.New(NewHandler(&out, "my-project")))
	t.Cleanup(func() { slog.SetDefault(previous) })
	return &out
}

func answer(status int) http.HandlerFunc {
	return func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(status) }
}

// serve runs one request through the middleware around next. A panic answers 500 with the body "on panic".
func serve(t *testing.T, next http.Handler, header http.Header) *httptest.ResponseRecorder {
	t.Helper()
	onPanic := func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusInternalServerError)
		_, _ = io.WriteString(w, "on panic")
	}
	handler := Middleware(func(*http.Request) string { return testRoute }, onPanic, next)
	req := httptest.NewRequestWithContext(t.Context(), http.MethodGet, "/v1/things/123?q=secret-words", nil)
	req.Header = header
	rec := httptest.NewRecorder()
	handler.ServeHTTP(rec, req)
	return rec
}

func TestMiddlewareWritesOneAccessLogPerRequest(t *testing.T) {
	for _, tc := range []struct {
		name         string
		next         http.HandlerFunc
		wantStatus   float64
		wantSeverity string
	}{
		{"success", answer(http.StatusNoContent), 204, "INFO"},
		{"client error", answer(http.StatusNotFound), 404, "INFO"},
		{"server error", answer(http.StatusServiceUnavailable), 503, "ERROR"},
		{"body without a status", func(w http.ResponseWriter, _ *http.Request) { _, _ = io.WriteString(w, "ok") }, 200, "INFO"},
		{"nothing written", func(http.ResponseWriter, *http.Request) {}, 200, "INFO"},
		{"early hints before the answer", func(w http.ResponseWriter, _ *http.Request) {
			w.WriteHeader(http.StatusEarlyHints)
			w.WriteHeader(http.StatusCreated)
		}, 201, "INFO"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			out := captureLog(t)

			serve(t, tc.next, http.Header{})

			line := onlyLine(t, out)
			if line["message"] != "request" || line["method"] != "GET" || line["route"] != testRoute {
				t.Errorf("line = %v, want message request, method GET and route %s", line, testRoute)
			}
			if line["status"] != tc.wantStatus || line["severity"] != tc.wantSeverity {
				t.Errorf("status = %v, severity = %v, want %v and %s", line["status"], line["severity"], tc.wantStatus, tc.wantSeverity)
			}
			if duration, ok := line["duration_ms"].(float64); !ok || duration < 0 {
				t.Errorf("duration_ms = %v, want a number", line["duration_ms"])
			}
			if strings.Contains(out.String(), "secret-words") {
				t.Errorf("log holds the query string: %s", out)
			}
		})
	}
}

func TestMiddlewareTakesTheTraceFromTheRequest(t *testing.T) {
	const fullName = "projects/my-project/traces/" + testTraceID
	for _, tc := range []struct{ name, header, value string }{
		{"traceparent", "traceparent", "00-" + testTraceID + "-00f067aa0ba902b7-01"},
		{"cloud trace context", "X-Cloud-Trace-Context", testTraceID + "/123;o=1"},
		{"cloud trace context without a span", "X-Cloud-Trace-Context", testTraceID},
		{"upper case", "X-Cloud-Trace-Context", strings.ToUpper(testTraceID) + "/123"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			out := captureLog(t)
			header := http.Header{}
			header.Set(tc.header, tc.value)

			serve(t, answer(http.StatusOK), header)

			if line := onlyLine(t, out); line[traceKey] != fullName {
				t.Errorf("trace = %v, want %s", line[traceKey], fullName)
			}
		})
	}
}

func TestMiddlewareMakesUpATraceIDWhenTheHeaderIsMissingOrInvalid(t *testing.T) {
	for _, tc := range []struct{ name, header, value string }{
		{"no header", "", ""},
		{"not hex", "X-Cloud-Trace-Context", strings.Repeat("z", 32) + "/1"},
		{"too short", "X-Cloud-Trace-Context", "abc123/1"},
		{"too long", "X-Cloud-Trace-Context", testTraceID + "00/1"},
		{"all zeros", "traceparent", "00-" + strings.Repeat("0", 32) + "-00f067aa0ba902b7-01"},
		{"traceparent without its parts", "traceparent", testTraceID},
	} {
		t.Run(tc.name, func(t *testing.T) {
			out := captureLog(t)
			header := http.Header{}
			if tc.header != "" {
				header.Set(tc.header, tc.value)
			}

			serve(t, answer(http.StatusOK), header)

			line := onlyLine(t, out)
			traceID, _ := line["trace_id"].(string)
			if !isTraceID(traceID) || traceID == testTraceID {
				t.Errorf("trace_id = %q, want a new one of 32 hex characters", traceID)
			}
			if _, ok := line[traceKey]; ok {
				t.Errorf("line names a Cloud trace that does not exist: %v", line)
			}
		})
	}
}

func TestMiddlewareTurnsAPanicIntoAnAnswerAndALogWithTheStack(t *testing.T) {
	out := captureLog(t)

	rec := serve(t, http.HandlerFunc(func(http.ResponseWriter, *http.Request) { panic("boom") }), http.Header{})

	if rec.Code != http.StatusInternalServerError || rec.Body.String() != "on panic" {
		t.Errorf("answer = %d %q, want 500 from onPanic", rec.Code, rec.Body)
	}
	lines := logLines(t, out)
	if len(lines) != 2 {
		t.Fatalf("log has %d lines, want the panic and the access log: %s", len(lines), out)
	}
	stack, _ := lines[0]["stack"].(string)
	if lines[0]["severity"] != "ERROR" || lines[0]["panic"] != "boom" || !strings.Contains(stack, "middleware_test.go") {
		t.Errorf("panic line = %v, want ERROR, boom and the stack of the handler", lines[0])
	}
	if lines[1]["message"] != "request" || lines[1]["status"] != float64(500) || lines[1]["severity"] != "ERROR" {
		t.Errorf("access log = %v, want status 500 as ERROR", lines[1])
	}
	if lines[0]["trace_id"] != lines[1]["trace_id"] {
		t.Errorf("trace_id differs: %v and %v", lines[0]["trace_id"], lines[1]["trace_id"])
	}
}

func TestMiddlewareOnlyLogsAPanicAfterTheHeadersWereSent(t *testing.T) {
	out := captureLog(t)

	rec := serve(t, http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		_, _ = io.WriteString(w, "partial")
		panic(errors.New("boom"))
	}), http.Header{})

	if rec.Code != http.StatusOK || rec.Body.String() != "partial" {
		t.Errorf("answer = %d %q, want the first one untouched", rec.Code, rec.Body)
	}
	lines := logLines(t, out)
	if len(lines) != 2 || lines[0]["panic"] != "boom" || lines[1]["status"] != float64(200) {
		t.Errorf("log = %s, want the panic and the access log with 200", out)
	}
}

func TestMiddlewarePassesErrAbortHandlerOn(t *testing.T) {
	out := captureLog(t)
	defer func() {
		if cause := recover(); !isAbort(cause) {
			t.Errorf("recovered %v, want http.ErrAbortHandler", cause)
		}
		if line := onlyLine(t, out); line["message"] != "request" {
			t.Errorf("line = %v, want only the access log", line)
		}
	}()

	serve(t, http.HandlerFunc(func(http.ResponseWriter, *http.Request) { panic(http.ErrAbortHandler) }), http.Header{})

	t.Error("the panic was swallowed")
}

func TestRecordUserPutsTheUserIntoEveryLaterLine(t *testing.T) {
	out := captureLog(t)
	inner := RecordUser(http.HandlerFunc(func(_ http.ResponseWriter, r *http.Request) {
		slog.InfoContext(r.Context(), "inside")
	}))
	gate := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		inner.ServeHTTP(w, r.WithContext(requestuser.WithUserID(r.Context(), testUserID)))
	})

	serve(t, gate, http.Header{})

	lines := logLines(t, out)
	if len(lines) != 2 || lines[0]["user_id"] != testUserID || lines[1]["user_id"] != testUserID {
		t.Errorf("log = %s, want user_id in the line of the handler and in the access log", out)
	}
}

func TestRecordUserLeavesOutTheUserOfAPublicRequest(t *testing.T) {
	out := captureLog(t)

	serve(t, RecordUser(answer(http.StatusOK)), http.Header{})

	if _, ok := onlyLine(t, out)["user_id"]; ok {
		t.Errorf("log = %s, want no user_id", out)
	}
}

func TestStatusRecorderReachesTheWriterOfTheServer(t *testing.T) {
	captureLog(t)
	rec := serve(t, http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		if err := http.NewResponseController(w).Flush(); err != nil {
			t.Errorf("Flush() error = %v, want the server's writer behind Unwrap", err)
		}
	}), http.Header{})

	if !rec.Flushed {
		t.Error("the answer was not flushed")
	}
}
