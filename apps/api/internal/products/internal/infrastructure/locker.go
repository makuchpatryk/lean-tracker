package infrastructure

import (
	"context"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
)

// offsyncLockKey is the advisory lock shared by sync, report and fix (Q12).
const offsyncLockKey int64 = 0x6f6666_73796e63 // "offsync"

// Locker implements the application Locker with a Postgres session advisory lock. The lock lives on
// one pooled connection that stays checked out until unlock.
type Locker struct{ pool *pgxpool.Pool }

// NewLocker returns a Locker taking its connection from pool.
func NewLocker(pool *pgxpool.Pool) *Locker { return &Locker{pool: pool} }

// TryLock takes the lock without waiting; acquired is false when another run holds it.
func (l *Locker) TryLock(ctx context.Context) (func(), bool, error) {
	conn, err := l.pool.Acquire(ctx)
	if err != nil {
		return nil, false, err
	}
	var acquired bool
	if err := conn.QueryRow(ctx, `select pg_try_advisory_lock($1)`, offsyncLockKey).Scan(&acquired); err != nil {
		conn.Release()
		return nil, false, err
	}
	if !acquired {
		conn.Release()
		return nil, false, nil
	}
	unlock := func() {
		// The run's context may be cancelled already; unlocking must still happen.
		ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
		defer cancel()
		if _, err := conn.Exec(ctx, `select pg_advisory_unlock($1)`, offsyncLockKey); err != nil {
			// A connection that failed to unlock is dropped, which ends the session and the lock.
			_ = conn.Conn().Close(ctx)
		}
		conn.Release()
	}
	return unlock, true, nil
}
