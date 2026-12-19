package application_test

import (
	"context"
	"errors"
	"testing"
	"time"

	"example.com/lean-tracker/apps/api/internal/kernel/limits"
	"example.com/lean-tracker/apps/api/internal/sync/internal/application"
	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
)

type fakeLimiter struct {
	allow  bool
	err    error
	keys   []string
	limit  int
	window time.Duration
}

func (f *fakeLimiter) Allow(_ context.Context, key string, limit int, window time.Duration) (bool, error) {
	f.keys = append(f.keys, key)
	f.limit, f.window = limit, window
	return f.allow, f.err
}

type fakePusher struct {
	calls int
	err   error
}

func (f *fakePusher) Execute(context.Context, string, application.PushInput) (application.PushResult, error) {
	f.calls++
	return application.PushResult{}, f.err
}

func TestThrottledPushCountsTheUserAtTwentyAMinuteAndRunsThePush(t *testing.T) {
	limiter, next := &fakeLimiter{allow: true}, &fakePusher{}

	_, err := application.NewThrottledPush(next, limiter).Execute(context.Background(), "user-a", application.PushInput{})

	if err != nil || next.calls != 1 {
		t.Fatalf("err = %v calls = %d; want the push to run", err, next.calls)
	}
	if len(limiter.keys) != 1 || limiter.keys[0] != "push:user-a" || limiter.limit != limits.SyncPushPerMinute || limiter.window != time.Minute {
		t.Fatalf("limiter got %v %d %v; want push:user-a, %d, a minute", limiter.keys, limiter.limit, limiter.window, limits.SyncPushPerMinute)
	}
}

func TestThrottledPushOverTheLimitIsRateLimitedAndNeverRunsThePush(t *testing.T) {
	next := &fakePusher{}

	_, err := application.NewThrottledPush(next, &fakeLimiter{allow: false}).Execute(context.Background(), "user-a", application.PushInput{})

	if !errors.Is(err, domain.ErrRateLimited) || next.calls != 0 {
		t.Fatalf("err = %v calls = %d; want ErrRateLimited and no push", err, next.calls)
	}
}

func TestThrottledPushFailsClosedWhenTheLimiterIsDown(t *testing.T) {
	next := &fakePusher{}

	_, err := application.NewThrottledPush(next, &fakeLimiter{err: errors.New("redis down")}).Execute(context.Background(), "user-a", application.PushInput{})

	if !errors.Is(err, domain.ErrRateLimiterUnavailable) || errors.Is(err, domain.ErrRateLimited) || next.calls != 0 {
		t.Fatalf("err = %v calls = %d; want ErrRateLimiterUnavailable and no push", err, next.calls)
	}
}

func TestThrottledPushPassesThePushErrorOn(t *testing.T) {
	boom := errors.New("boom")

	_, err := application.NewThrottledPush(&fakePusher{err: boom}, &fakeLimiter{allow: true}).Execute(context.Background(), "user-a", application.PushInput{})

	if !errors.Is(err, boom) {
		t.Fatalf("err = %v, want the push error", err)
	}
}
