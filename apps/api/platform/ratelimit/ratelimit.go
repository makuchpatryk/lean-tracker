// Package ratelimit counts calls per key in a shared Redis, so a limit holds for one user whatever
// instance serves the request (SEC1, SEC2). On the same client it keeps short-lived values that every
// instance must see: a started sign-in (PKCE) and the pause towards Open Food Facts. It only counts and
// keeps: which keys exist and what they mean is decided by the modules that use it.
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

// Limiter is a fixed-window counter and a store of expiring values on Redis.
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

// Put keeps value under key for ttl and reports whether it was stored; false means the key is already taken
// and its value is unchanged (SET NX EX).
func (l *Limiter) Put(ctx context.Context, key, value string, ttl time.Duration) (bool, error) {
	stored, err := l.client.SetNX(ctx, key, value, ttl).Result()
	if err != nil {
		return false, fmt.Errorf("ratelimit: put %s: %w", keyKind(key), err)
	}
	return stored, nil
}

// Take returns the value of key and removes it in one step (GETDEL), so of two callers only one gets it.
// False means there is no such key: never stored, expired or already taken.
func (l *Limiter) Take(ctx context.Context, key string) (string, bool, error) {
	value, err := l.client.GetDel(ctx, key).Result()
	if errors.Is(err, redis.Nil) {
		return "", false, nil
	}
	if err != nil {
		return "", false, fmt.Errorf("ratelimit: take %s: %w", keyKind(key), err)
	}
	return value, true, nil
}

// Has reports whether key holds a value that has not expired.
func (l *Limiter) Has(ctx context.Context, key string) (bool, error) {
	n, err := l.client.Exists(ctx, key).Result()
	if err != nil {
		return false, fmt.Errorf("ratelimit: look up %s: %w", keyKind(key), err)
	}
	return n > 0, nil
}

// keyKind is the part of key before the first colon: errors name the kind of key, never the user id
// or the secret after it.
func keyKind(key string) string {
	kind, _, _ := strings.Cut(key, ":")
	return kind
}
