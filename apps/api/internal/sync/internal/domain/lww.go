package domain

import "time"

// Decision says what the server does with an incoming record once it knows the stored one.
type Decision int

// Decisions of Resolve.
const (
	// Apply writes the incoming record: it is newer than the stored one or there is none.
	Apply Decision = iota
	// KeepServer leaves the stored record: it is newer.
	KeepServer
	// Unchanged leaves the stored record and its server_seq: both carry the same timestamp, which is
	// usually the same push retried after a lost response (D-77).
	Unchanged
)

// Clamp caps a client timestamp at the server's now, so a phone with its clock set ahead cannot win
// every conflict forever. It reports whether it changed the value. The result is UTC and truncated
// to microseconds, the precision of timestamptz, so comparisons with stored values are exact.
func Clamp(updatedAt, now time.Time) (time.Time, bool) {
	now = now.UTC().Truncate(time.Microsecond)
	updatedAt = updatedAt.UTC().Truncate(time.Microsecond)
	if updatedAt.After(now) {
		return now, true
	}
	return updatedAt, false
}

// ClampPtr is Clamp for an optional tombstone time.
func ClampPtr(at *time.Time, now time.Time) (*time.Time, bool) {
	if at == nil {
		return nil, false
	}
	clamped, changed := Clamp(*at, now)
	return &clamped, changed
}

// Resolve is the last-writer-wins rule on the whole record (FR-013): the later updated_at wins,
// deletions included, so a later edit brings back a deleted record. stored is nil when the server has
// no such record.
func Resolve(incoming time.Time, stored *time.Time) Decision {
	switch {
	case stored == nil, incoming.After(*stored):
		return Apply
	case incoming.Equal(*stored):
		return Unchanged
	default:
		return KeepServer
	}
}

// Outcome is how a push treats one incoming record. The zero value is a plain acceptance.
type Outcome struct {
	// Rejected is the reason the record was refused; empty when it was not.
	Rejected RejectionCode
	// SendVersion tells the phone to replace its row with the server's: the server kept its own record
	// (lost conflict, rejection of an existing record) or changed the incoming one (clamped time).
	SendVersion bool
}

// Classify turns the decision for a record that reached the store into an outcome. clamped says that
// its timestamp was moved back to the server's now; the stored row then differs from what the phone
// holds, so the phone needs the server's version.
func Classify(decision Decision, clamped bool) Outcome {
	switch decision {
	case KeepServer:
		return Outcome{SendVersion: true}
	case Apply:
		return Outcome{SendVersion: clamped}
	default:
		return Outcome{}
	}
}

// Rejected is the outcome of a record the server refused. A refused record that exists on the server
// comes back with the server's version, so the phone can replace its row; one that does not exist
// there, or that belongs to someone else (FORBIDDEN), comes back without it and the phone drops it.
func Rejected(code RejectionCode, existsOnServer bool) Outcome {
	return Outcome{Rejected: code, SendVersion: existsOnServer && code != CodeForbidden}
}
