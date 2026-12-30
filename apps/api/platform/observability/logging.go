// Package observability makes the API's logs readable in Google Cloud Logging: a slog handler that writes the
// field names Cloud Logging knows and ties every line of a request to its trace and account, and the HTTP
// middleware that starts that data, recovers panics and writes one access log per request (AD23).
package observability

import (
	"context"
	"io"
	"log/slog"
)

// traceKey is the field Cloud Logging groups the lines of one request by.
const traceKey = "logging.googleapis.com/trace"

type requestInfoKey struct{}

// requestInfo is what the log lines of one request share. Middleware puts a pointer into the context, because
// the user is known only further in (RecordUser), while the access log is written by the outermost layer.
type requestInfo struct {
	traceID   string // 32 hex characters
	fromCloud bool   // the trace ID came with the request, so Cloud Logging has a trace to group by
	userID    string // empty until RecordUser runs, and on a request without an account
}

func requestInfoOf(ctx context.Context) (*requestInfo, bool) {
	info, ok := ctx.Value(requestInfoKey{}).(*requestInfo)
	return info, ok
}

// NewHandler returns a handler that writes JSON lines to w with `severity` and `message` instead of slog's
// `level` and `msg`. A line logged with the context of a request also gets the trace and, when known, the
// `user_id`. projectID builds the name of the trace; without it, or without a trace from the request, the line
// gets a plain `trace_id`.
func NewHandler(w io.Writer, projectID string) slog.Handler {
	return contextHandler{
		Handler:   slog.NewJSONHandler(w, &slog.HandlerOptions{ReplaceAttr: cloudLoggingNames}),
		projectID: projectID,
	}
}

// contextHandler adds the data of the request in the context to each record.
type contextHandler struct {
	slog.Handler
	projectID string
}

// Handle implements slog.Handler.
func (h contextHandler) Handle(ctx context.Context, record slog.Record) error {
	info, ok := requestInfoOf(ctx)
	if !ok {
		return h.Handler.Handle(ctx, record)
	}
	record = record.Clone()
	if h.projectID != "" && info.fromCloud {
		record.AddAttrs(slog.String(traceKey, "projects/"+h.projectID+"/traces/"+info.traceID))
	} else {
		record.AddAttrs(slog.String("trace_id", info.traceID))
	}
	if info.userID != "" {
		record.AddAttrs(slog.String("user_id", info.userID))
	}
	return h.Handler.Handle(ctx, record)
}

// WithAttrs implements slog.Handler; the embedded method would return the JSON handler without the wrapper.
func (h contextHandler) WithAttrs(attrs []slog.Attr) slog.Handler {
	h.Handler = h.Handler.WithAttrs(attrs)
	return h
}

// WithGroup implements slog.Handler; see WithAttrs. The fields of the request land in the open group, where
// Cloud Logging does not look for the trace, so the API's own loggers use no groups.
func (h contextHandler) WithGroup(name string) slog.Handler {
	h.Handler = h.Handler.WithGroup(name)
	return h
}

// cloudLoggingNames renames slog's built-in fields to the ones Cloud Logging reads.
func cloudLoggingNames(groups []string, attr slog.Attr) slog.Attr {
	if len(groups) > 0 {
		return attr
	}
	switch attr.Key {
	case slog.LevelKey:
		if level, ok := attr.Value.Any().(slog.Level); ok {
			return slog.String("severity", severity(level))
		}
	case slog.MessageKey:
		attr.Key = "message"
	}
	return attr
}

// severity is the Cloud Logging name of a level. The names are the same but for the warning.
func severity(level slog.Level) string {
	if level == slog.LevelWarn {
		return "WARNING"
	}
	return level.String()
}
