package observability

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"strings"
	"testing"
)

const (
	testTraceID = "4bf92f3577b34da6a3ce929d0e0e4736"
	testUserID  = "0b6a1d3c-6c6e-4f0e-9d5e-6f6c5d8f3a11"
)

func withInfo(info requestInfo) context.Context {
	return context.WithValue(context.Background(), requestInfoKey{}, &info)
}

// logLines decodes the JSON lines in out.
func logLines(t *testing.T, out *bytes.Buffer) []map[string]any {
	t.Helper()
	var lines []map[string]any
	for line := range strings.Lines(out.String()) {
		var fields map[string]any
		if err := json.Unmarshal([]byte(line), &fields); err != nil {
			t.Fatalf("log line %q is not JSON: %v", line, err)
		}
		lines = append(lines, fields)
	}
	return lines
}

// onlyLine decodes the single JSON line in out.
func onlyLine(t *testing.T, out *bytes.Buffer) map[string]any {
	t.Helper()
	lines := logLines(t, out)
	if len(lines) != 1 {
		t.Fatalf("log has %d lines, want 1: %s", len(lines), out)
	}
	return lines[0]
}

func TestHandlerNamesTheLevelAsCloudLoggingSeverity(t *testing.T) {
	for level, want := range map[slog.Level]string{
		slog.LevelInfo: "INFO", slog.LevelWarn: "WARNING", slog.LevelError: "ERROR",
	} {
		t.Run(want, func(t *testing.T) {
			var out bytes.Buffer

			slog.New(NewHandler(&out, "")).Log(t.Context(), level, "hello")

			line := onlyLine(t, &out)
			if line["severity"] != want {
				t.Errorf("severity = %v, want %s", line["severity"], want)
			}
			if _, ok := line["level"]; ok {
				t.Errorf("line still has level: %v", line)
			}
		})
	}
}

func TestHandlerWritesTheMessageAndTheErrorText(t *testing.T) {
	var out bytes.Buffer

	slog.New(NewHandler(&out, "")).Error("request failed", "error", errors.New("boom"))

	line := onlyLine(t, &out)
	if line["message"] != "request failed" || line["error"] != "boom" {
		t.Errorf("line = %v, want message and error", line)
	}
	if _, ok := line["msg"]; ok {
		t.Errorf("line still has msg: %v", line)
	}
}

func TestHandlerAddsTheTraceOfTheRequest(t *testing.T) {
	const fullName = "projects/my-project/traces/" + testTraceID
	for _, tc := range []struct {
		name      string
		projectID string
		fromCloud bool
		wantTrace any
		wantID    any
	}{
		{"project and trace from the request", "my-project", true, fullName, nil},
		{"no project", "", true, nil, testTraceID},
		{"made-up trace", "my-project", false, nil, testTraceID},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var out bytes.Buffer
			ctx := withInfo(requestInfo{traceID: testTraceID, fromCloud: tc.fromCloud})

			slog.New(NewHandler(&out, tc.projectID)).InfoContext(ctx, "hello")

			line := onlyLine(t, &out)
			if line[traceKey] != tc.wantTrace || line["trace_id"] != tc.wantID {
				t.Errorf("trace = %v, trace_id = %v, want %v and %v", line[traceKey], line["trace_id"], tc.wantTrace, tc.wantID)
			}
		})
	}
}

func TestHandlerAddsTheUserOnlyWhenKnown(t *testing.T) {
	for name, want := range map[string]any{"known": testUserID, "unknown": nil} {
		t.Run(name, func(t *testing.T) {
			var out bytes.Buffer
			userID, _ := want.(string)

			slog.New(NewHandler(&out, "")).InfoContext(withInfo(requestInfo{traceID: testTraceID, userID: userID}), "hello")

			if line := onlyLine(t, &out); line["user_id"] != want {
				t.Errorf("user_id = %v, want %v", line["user_id"], want)
			}
		})
	}
}

func TestHandlerAddsNothingOutsideARequest(t *testing.T) {
	var out bytes.Buffer

	slog.New(NewHandler(&out, "my-project")).Info("api listening")

	line := onlyLine(t, &out)
	for _, key := range []string{traceKey, "trace_id", "user_id"} {
		if _, ok := line[key]; ok {
			t.Errorf("line has %s outside a request: %v", key, line)
		}
	}
}

func TestHandlerKeepsTheRequestDataInDerivedLoggers(t *testing.T) {
	ctx := withInfo(requestInfo{traceID: testTraceID})
	var out bytes.Buffer
	logger := slog.New(NewHandler(&out, ""))

	logger.With("version", "abc").InfoContext(ctx, "with attributes")
	logger.WithGroup("group").InfoContext(ctx, "with a group")

	lines := logLines(t, &out)
	if len(lines) != 2 {
		t.Fatalf("log has %d lines, want 2", len(lines))
	}
	if lines[0]["version"] != "abc" || lines[0]["trace_id"] != testTraceID {
		t.Errorf("line = %v, want version and trace_id", lines[0])
	}
	if group, _ := lines[1]["group"].(map[string]any); group["trace_id"] != testTraceID {
		t.Errorf("line = %v, want trace_id in the group", lines[1])
	}
}
