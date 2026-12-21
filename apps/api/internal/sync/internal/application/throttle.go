package application

import (
	"context"
	"fmt"
	"time"

	"example.com/lean-tracker/apps/api/internal/kernel/limits"
	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
)

// pushExecutor is what ThrottledPush wraps; *Push implements it.
type pushExecutor interface {
	Execute(ctx context.Context, userID string, in PushInput) (PushResult, error)
}

// ThrottledPush is a Push that a user may start at most limits.SyncPushPerMinute times a minute (SEC1). The
// count is shared by all instances through the RateLimiter, and a refused call never reaches the push.
type ThrottledPush struct {
	next    pushExecutor
	limiter domain.RateLimiter
}

// NewThrottledPush returns next behind the per-user push limit.
func NewThrottledPush(next pushExecutor, limiter domain.RateLimiter) *ThrottledPush {
	return &ThrottledPush{next: next, limiter: limiter}
}

// Execute counts the call and runs the push when it is within the limit. A call over the limit is
// domain.ErrRateLimited; when the limiter cannot count the push is refused as domain.ErrRateLimiterUnavailable,
// so a broken limiter never means unlimited pushes.
func (t *ThrottledPush) Execute(ctx context.Context, userID string, in PushInput) (PushResult, error) {
	allowed, err := t.limiter.Allow(ctx, "push:"+userID, limits.SyncPushPerMinute, time.Minute)
	if err != nil {
		return PushResult{}, fmt.Errorf("%w: %w", domain.ErrRateLimiterUnavailable, err)
	}
	if !allowed {
		return PushResult{}, domain.ErrRateLimited
	}
	return t.next.Execute(ctx, userID, in)
}
