// Package ratelimit counts calls per key in a shared Redis, so a limit holds for one user whatever
// instance serves the request (SEC1, SEC2). It only counts: which keys exist and how many calls they
// get is decided by the modules that use it.
package ratelimit

import (
	"context"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/redis/go-redis/v9"
)

const (
	dialTimeout = 2 * time.Second
	ioTimeout   = 2 * time.Second
)

// Limiter is a fixed-window counter on Redis.
type Limiter struct {
	client *redis.Client
}

// Open builds a Limiter for a redis:// or rediss:// URL. The URL can hold a password, so no error echoes it.
// The connection is made on first use: Redis being down at start must not stop the API.
func Open(redisURL string) (*Limiter, error) {
	opts, err := redis.ParseURL(redisURL)
	if err != nil {
		return nil, errors.New("ratelimit: REDIS_URL is not a valid redis:// or rediss:// URL")
	}
	opts.DialTimeout = dialTimeout
	opts.ReadTimeout = ioTimeout
	opts.WriteTimeout = ioTimeout
	opts.MaxRetries = 1
	return &Limiter{client: redis.NewClient(opts)}, nil
}

// Close releases the connections.
func (l *Limiter) Close() error { return l.client.Close() }

// Allow counts one call of key and reports whether it is within limit calls per window. The window starts
// at the first call; INCR and EXPIRE ... NX run in one transaction, so a key can never be left without an
// expiry. A Redis failure is an error, never a refusal: the caller decides whether to fail open or closed.
func (l *Limiter) Allow(ctx context.Context, key string, limit int, window time.Duration) (bool, error) {
	pipe := l.client.TxPipeline()
	count := pipe.Incr(ctx, key)
	pipe.ExpireNX(ctx, key, window)
	if _, err := pipe.Exec(ctx); err != nil {
		return false, fmt.Errorf("ratelimit: count %s: %w", keyKind(key), err)
	}
	return count.Val() <= int64(limit), nil
}

// keyKind is the part of key before the first colon: errors name the kind of limit, never the user id.
func keyKind(key string) string {
	kind, _, _ := strings.Cut(key, ":")
	return kind
}
