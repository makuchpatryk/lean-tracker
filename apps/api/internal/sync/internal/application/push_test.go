package application_test

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"testing"
	"time"

	"example.com/lean-tracker/apps/api/internal/kernel/limits"
	"example.com/lean-tracker/apps/api/internal/sync/internal/application"
	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
)

const user = "user-a"

type pushEnv struct {
	store *fakeStore
	uow   *fakeUOW
	push  *application.Push
	seq   *int64
}

func newPushEnv() *pushEnv {
	seq := new(int64)
	store := newFakeStore(domain.Entries, seq)
	uow := &fakeUOW{stores: []*fakeStore{store}}
	return &pushEnv{store: store, uow: uow, seq: seq, push: application.NewPush(uow, fixedClock{now}, &fakeUsers{}, []domain.Store{store})}
}

func (e *pushEnv) run(t *testing.T, records ...json.RawMessage) application.PushResult {
	t.Helper()
	res, err := e.push.Execute(context.Background(), user, application.PushInput{domain.Entries: records})
	if err != nil {
		t.Fatalf("push: %v", err)
	}
	return res
}

func versionKeys(res application.PushResult, c domain.Collection) []string {
	var keys []string
	for _, r := range res.Versions[c] {
		keys = append(keys, r.Key)
	}
	return keys
}

func TestPushAppliesNewerRecordAndReportsNothing(t *testing.T) {
	env := newPushEnv()
	env.store.seed(user, "a", now.Add(-time.Hour))

	res := env.run(t, payload("a", now.Add(-time.Minute), ""))

	if len(res.Rejected) != 0 || len(res.Versions[domain.Entries]) != 0 {
		t.Fatalf("got %+v; want an empty answer", res)
	}
	if got := env.store.user(user)["a"].rec.UpdatedAt; !got.Equal(now.Add(-time.Minute)) {
		t.Fatalf("stored stamp = %v; want the incoming one", got)
	}
}

func TestPushStoresRecordTheServerDoesNotHave(t *testing.T) {
	env := newPushEnv()

	res := env.run(t, payload("new", now.Add(-time.Minute), ""))

	if _, ok := env.store.user(user)["new"]; !ok || len(res.Rejected) != 0 || len(res.Versions[domain.Entries]) != 0 {
		t.Fatalf("got %+v; stored %v", res, env.store.user(user))
	}
}

func TestPushLosingRecordKeepsServerVersionAndReturnsIt(t *testing.T) {
	env := newPushEnv()
	env.store.seed(user, "a", now.Add(-time.Minute))

	res := env.run(t, payload("a", now.Add(-time.Hour), ""))

	if len(env.store.puts) != 0 {
		t.Fatalf("an older record was written: %v", env.store.puts)
	}
	if got := versionKeys(res, domain.Entries); len(got) != 1 || got[0] != "a" || len(res.Rejected) != 0 {
		t.Fatalf("got %+v; want server version of a, nothing rejected", res)
	}
	if !res.Versions[domain.Entries][0].UpdatedAt.Equal(now.Add(-time.Minute)) {
		t.Fatalf("version carries %v; want the server stamp", res.Versions[domain.Entries][0].UpdatedAt)
	}
}

func TestPushTieChangesNothingAndCountsAsAccepted(t *testing.T) {
	env := newPushEnv()
	at := now.Add(-time.Minute)
	env.store.seed(user, "a", at)
	seqBefore := env.store.user(user)["a"].seq

	res := env.run(t, payload("a", at, ""))

	if len(env.store.puts) != 0 || env.store.user(user)["a"].seq != seqBefore {
		t.Fatal("a tie must not write or bump server_seq")
	}
	if len(res.Rejected) != 0 || len(res.Versions[domain.Entries]) != 0 {
		t.Fatalf("got %+v; a tie is accepted without a version", res)
	}
}

func TestPushClampsFutureTimeAndReturnsTheClampedVersion(t *testing.T) {
	env := newPushEnv()

	res := env.run(t, payload("a", now.Add(72*time.Hour), ""))

	stored := env.store.user(user)["a"].rec
	if !stored.UpdatedAt.Equal(now) {
		t.Fatalf("stored stamp = %v; want the server's now %v", stored.UpdatedAt, now)
	}
	if got := versionKeys(res, domain.Entries); len(got) != 1 || got[0] != "a" {
		t.Fatalf("versions = %v; the phone must get the clamped record back", got)
	}
	if !res.Versions[domain.Entries][0].UpdatedAt.Equal(now) {
		t.Fatalf("returned stamp = %v; want %v", res.Versions[domain.Entries][0].UpdatedAt, now)
	}
}

func TestPushClampsTombstoneTimeToo(t *testing.T) {
	env := newPushEnv()
	future := now.Add(time.Hour)

	env.run(t, tombstone("a", future))

	stored := env.store.user(user)["a"].rec
	if stored.DeletedAt == nil || !stored.DeletedAt.Equal(now) || !stored.UpdatedAt.Equal(now) {
		t.Fatalf("stored = %+v; want both stamps clamped to now", stored)
	}
}

func TestPushLaterEditRestoresDeletedRecord(t *testing.T) {
	env := newPushEnv()
	env.store.seed(user, "a", now.Add(-time.Hour))
	deleted := now.Add(-time.Minute)
	row := env.store.user(user)["a"]
	row.rec.UpdatedAt, row.rec.DeletedAt = deleted, &deleted
	env.store.user(user)["a"] = row

	res := env.run(t, payload("a", now.Add(-time.Second), ""))

	got := env.store.user(user)["a"].rec
	if got.DeletedAt != nil || len(res.Versions[domain.Entries]) != 0 {
		t.Fatalf("stored = %+v res = %+v; want the edit to win", got, res)
	}
}

func TestPushRefusalOfExistingRecordCarriesServerVersion(t *testing.T) {
	env := newPushEnv()
	env.store.seed(user, "a", now.Add(-time.Hour))

	res := env.run(t, payload("a", now.Add(-time.Minute), "duplicate"))

	if len(res.Rejected) != 1 || res.Rejected[0].Code != domain.CodeDuplicateBarcode || res.Rejected[0].Key != "a" {
		t.Fatalf("rejected = %+v", res.Rejected)
	}
	if got := versionKeys(res, domain.Entries); len(got) != 1 || got[0] != "a" {
		t.Fatalf("versions = %v; want the stored record", got)
	}
}

func TestPushRefusalOfUnknownRecordHasNoVersion(t *testing.T) {
	env := newPushEnv()

	res := env.run(t, payload("fresh", now.Add(-time.Minute), "duplicate"))

	if len(res.Rejected) != 1 || len(res.Versions[domain.Entries]) != 0 {
		t.Fatalf("got %+v; want a rejection without a version", res)
	}
}

func TestPushForbiddenNeverLeaksAVersion(t *testing.T) {
	env := newPushEnv()
	env.store.seed(user, "a", now.Add(-time.Hour)) // exists for this user, still refused

	res := env.run(t, payload("a", now.Add(-time.Minute), "forbidden"))

	if len(res.Rejected) != 1 || res.Rejected[0].Code != domain.CodeForbidden || len(res.Versions[domain.Entries]) != 0 {
		t.Fatalf("got %+v; FORBIDDEN must come without a version", res)
	}
}

func TestPushDecodeRefusalIsReportedWithItsKeyAndSendsExistingVersion(t *testing.T) {
	env := newPushEnv()
	env.store.seed(user, "a", now.Add(-time.Hour))

	res := env.run(t, payload("a", now.Add(-time.Minute), "invalid"), payload("zzz", now, "invalid"))

	if len(res.Rejected) != 2 || res.Rejected[0].Code != domain.CodeValidation {
		t.Fatalf("rejected = %+v", res.Rejected)
	}
	if got := versionKeys(res, domain.Entries); len(got) != 1 || got[0] != "a" {
		t.Fatalf("versions = %v; want only the record that exists", got)
	}
}

func TestPushUnreadableRecordIsRejectedWithEmptyKey(t *testing.T) {
	env := newPushEnv()

	res := env.run(t, json.RawMessage(`{`))

	if len(res.Rejected) != 1 || res.Rejected[0].Key != "" || res.Rejected[0].Code != domain.CodeValidation {
		t.Fatalf("rejected = %+v", res.Rejected)
	}
}

func TestPushRefusedRecordDoesNotStopTheRestOfTheBatch(t *testing.T) {
	env := newPushEnv()

	res := env.run(t,
		payload("ok1", now.Add(-time.Minute), ""),
		payload("bad", now.Add(-time.Minute), "forbidden"),
		payload("ok2", now.Add(-time.Minute), ""),
	)

	rows := env.store.user(user)
	if _, ok := rows["ok1"]; !ok {
		t.Error("ok1 missing")
	}
	if _, ok := rows["ok2"]; !ok {
		t.Error("ok2 missing")
	}
	if _, ok := rows["bad"]; ok || len(res.Rejected) != 1 {
		t.Errorf("bad stored=%v rejected=%+v", ok, res.Rejected)
	}
}

func TestPushRunsUnderOneWriteForTheUser(t *testing.T) {
	env := newPushEnv()

	env.run(t, payload("a", now.Add(-time.Minute), ""), payload("b", now.Add(-time.Minute), ""))

	if env.uow.writes != 1 || env.uow.lockedFor != user || !env.uow.committed {
		t.Fatalf("writes=%d lockedFor=%q committed=%v", env.uow.writes, env.uow.lockedFor, env.uow.committed)
	}
}

func TestPushInfrastructureErrorRollsBackTheWholeBatch(t *testing.T) {
	env := newPushEnv()
	env.store.putErr = errors.New("connection lost")

	_, err := env.push.Execute(context.Background(), user, application.PushInput{domain.Entries: {payload("a", now.Add(-time.Minute), "")}})

	if err == nil || env.uow.committed {
		t.Fatalf("err=%v committed=%v; want an error and no commit", err, env.uow.committed)
	}
}

func TestPushOfMoreThanLimitIsInvalidAndOpensNoTransaction(t *testing.T) {
	env := newPushEnv()
	var records []json.RawMessage
	for i := range 501 {
		records = append(records, payload(fmt.Sprint(i), now, ""))
	}

	_, err := env.push.Execute(context.Background(), user, application.PushInput{domain.Entries: records})

	if !errors.Is(err, domain.ErrInvalidRequest) || env.uow.writes != 0 {
		t.Fatalf("err=%v writes=%d", err, env.uow.writes)
	}
}

func TestPushOfExactlyTheLimitIsAccepted(t *testing.T) {
	env := newPushEnv()
	var records []json.RawMessage
	for i := range 500 {
		records = append(records, payload(fmt.Sprint(i), now.Add(-time.Minute), ""))
	}

	if _, err := env.push.Execute(context.Background(), user, application.PushInput{domain.Entries: records}); err != nil {
		t.Fatal(err)
	}
}

func TestPushKeepsOnlyTheLatestOfTwoRecordsWithOneKey(t *testing.T) {
	env := newPushEnv()

	env.run(t, payload("a", now.Add(-time.Minute), "newer"), payload("a", now.Add(-time.Hour), "older"))

	rec := env.store.user(user)["a"].rec
	if !rec.UpdatedAt.Equal(now.Add(-time.Minute)) || len(env.store.puts) != 1 {
		t.Fatalf("stored %v after %d puts; want the later copy once", rec.UpdatedAt, len(env.store.puts))
	}
}

func TestPushRollsBackARefusedRecordsWritesWithItsSavepoint(t *testing.T) {
	// The savepoint of a refused record undoes what the store wrote before refusing.
	env := newPushEnv()
	failing := &writeThenRefuse{fakeStore: env.store}
	push := application.NewPush(env.uow, fixedClock{now}, &fakeUsers{}, []domain.Store{failing})

	res, err := push.Execute(context.Background(), user, application.PushInput{domain.Entries: {payload("a", now.Add(-time.Minute), "")}})

	if err != nil || len(res.Rejected) != 1 {
		t.Fatalf("res=%+v err=%v", res, err)
	}
	if _, ok := env.store.user(user)["a"]; ok {
		t.Fatal("the half-written row survived the savepoint rollback")
	}
}

type writeThenRefuse struct{ *fakeStore }

func (s *writeThenRefuse) Put(ctx context.Context, q domain.Querier, user string, rec domain.Record) error {
	s.user(user)[rec.Key] = fakeRow{rec: rec}
	return domain.Reject(domain.CodeDuplicateBarcode, "late")
}

func TestPushCallsAfterPushOnceForACollectionWithRecordsAndNotForOthers(t *testing.T) {
	seq := new(int64)
	entries := &afterPushStore{newFakeStore(domain.Entries, seq)}
	recents := &afterPushStore{newFakeStore(domain.Recents, seq)}
	uow := &fakeUOW{stores: []*fakeStore{entries.fakeStore, recents.fakeStore}}
	push := application.NewPush(uow, fixedClock{now}, &fakeUsers{}, []domain.Store{entries, recents})

	_, err := push.Execute(context.Background(), user, application.PushInput{
		domain.Recents: {payload("r1", now.Add(-time.Minute), ""), payload("r2", now.Add(-time.Minute), "")},
	})

	if err != nil || recents.afterPush != 1 || entries.afterPush != 0 {
		t.Fatalf("err=%v afterPush recents=%d entries=%d; want 1 and 0", err, recents.afterPush, entries.afterPush)
	}
}

func TestPushSkipsStoresWithNoRecords(t *testing.T) {
	seq := new(int64)
	entries, products := newFakeStore(domain.Entries, seq), newFakeStore(domain.Products, seq)
	uow := &fakeUOW{stores: []*fakeStore{entries, products}}
	push := application.NewPush(uow, fixedClock{now}, &fakeUsers{}, []domain.Store{entries, products})

	if _, err := push.Execute(context.Background(), user, application.PushInput{domain.Products: {payload("p", now.Add(-time.Minute), "")}}); err != nil {
		t.Fatal(err)
	}

	if entries.storedCall != 0 || products.storedCall == 0 {
		t.Fatalf("stored calls: entries=%d products=%d", entries.storedCall, products.storedCall)
	}
}

func TestPushWritesEveryCollectionOfTheBatch(t *testing.T) {
	seq := new(int64)
	entries, products := newFakeStore(domain.Entries, seq), newFakeStore(domain.Products, seq)
	uow := &fakeUOW{stores: []*fakeStore{entries, products}}
	push := application.NewPush(uow, fixedClock{now}, &fakeUsers{}, []domain.Store{entries, products})

	_, err := push.Execute(context.Background(), user, application.PushInput{
		domain.Entries:  {payload("e", now.Add(-time.Minute), "")},
		domain.Products: {payload("p", now.Add(-time.Minute), "")},
	})

	if err != nil || len(entries.puts) != 1 || len(products.puts) != 1 {
		t.Fatalf("err=%v entries=%d products=%d", err, len(entries.puts), len(products.puts))
	}
}

func TestPushOfADeletedAccountIsRefusedBeforeAnyWrite(t *testing.T) {
	seq := new(int64)
	store := newFakeStore(domain.Entries, seq)
	uow := &fakeUOW{stores: []*fakeStore{store}}
	push := application.NewPush(uow, fixedClock{now}, &fakeUsers{gone: map[string]bool{user: true}}, []domain.Store{store})

	_, err := push.Execute(context.Background(), user, application.PushInput{domain.Entries: {payload("e1", now, "")}})

	if !errors.Is(err, domain.ErrAccountGone) {
		t.Fatalf("err = %v, want ErrAccountGone", err)
	}
	if len(store.puts) != 0 || store.storedCall != 0 || uow.committed {
		t.Errorf("a deleted account was written: puts=%d stored=%d committed=%v", len(store.puts), store.storedCall, uow.committed)
	}
}

func TestPushFailsWhenTheUserCheckFails(t *testing.T) {
	store := newFakeStore(domain.Entries, new(int64))
	push := application.NewPush(&fakeUOW{stores: []*fakeStore{store}}, fixedClock{now}, &fakeUsers{err: errors.New("db down")}, []domain.Store{store})

	_, err := push.Execute(context.Background(), user, application.PushInput{domain.Entries: {payload("e1", now, "")}})

	if err == nil || errors.Is(err, domain.ErrAccountGone) {
		t.Fatalf("err = %v, want a plain error that is not ErrAccountGone", err)
	}
}

func seedMany(s *fakeStore, n int) {
	for i := range n {
		s.seed(user, fmt.Sprintf("seed-%d", i), now.Add(-time.Hour))
	}
}

func TestPushAcceptsANewRowThatFillsTheCap(t *testing.T) {
	env := newPushEnv()
	seedMany(env.store, limits.SyncEntriesMax-1)

	res := env.run(t, payload("last", now.Add(-time.Minute), ""))

	if len(res.Rejected) != 0 || len(env.store.user(user)) != limits.SyncEntriesMax {
		t.Fatalf("rows = %d, rejected = %v; want the push stored at the cap", len(env.store.user(user)), res.Rejected)
	}
}

func TestPushOverTheCapIsRefusedAsAWholeAndStoresNothing(t *testing.T) {
	env := newPushEnv()
	seedMany(env.store, limits.SyncEntriesMax)

	_, err := env.push.Execute(context.Background(), user, application.PushInput{domain.Entries: {
		payload("seed-1", now.Add(-time.Minute), ""), payload("new-1", now.Add(-time.Minute), ""),
	}})

	if !errors.Is(err, domain.ErrQuotaExceeded) {
		t.Fatalf("err = %v, want ErrQuotaExceeded", err)
	}
	if len(env.store.user(user)) != limits.SyncEntriesMax || len(env.store.puts) != 0 || env.uow.committed {
		t.Errorf("rows = %d puts = %d committed = %v; want nothing stored, not even the edit of an existing row", len(env.store.user(user)), len(env.store.puts), env.uow.committed)
	}
}

func TestPushEditOfExistingRowsAtTheCapPasses(t *testing.T) {
	env := newPushEnv()
	seedMany(env.store, limits.SyncEntriesMax)

	res := env.run(t, payload("seed-5", now.Add(-time.Minute), ""), tombstone("seed-6", now.Add(-time.Minute)))

	if len(res.Rejected) != 0 || len(env.store.puts) != 2 {
		t.Fatalf("puts = %d rejected = %v; want both edits stored", len(env.store.puts), res.Rejected)
	}
	if env.store.countCalls != 0 {
		t.Errorf("the rows were counted %d times for a batch with no new row", env.store.countCalls)
	}
}

func TestPushCountsEachNewKeyOnceWhenTheBatchRepeatsIt(t *testing.T) {
	env := newPushEnv()
	seedMany(env.store, limits.SyncEntriesMax-1)

	res := env.run(t, payload("same", now.Add(-time.Hour), ""), payload("same", now.Add(-time.Minute), ""))

	if len(res.Rejected) != 0 || len(env.store.user(user)) != limits.SyncEntriesMax {
		t.Fatalf("rows = %d; want one new row for two copies of a key", len(env.store.user(user)))
	}
}

func TestPushQuotaOfALaterCollectionRollsBackTheEarlierOnes(t *testing.T) {
	seq := new(int64)
	entries, products := newFakeStore(domain.Entries, seq), newFakeStore(domain.Products, seq)
	for i := range limits.SyncOwnProductsMax {
		products.seed(user, fmt.Sprintf("p-%d", i), now.Add(-time.Hour))
	}
	uow := &fakeUOW{stores: []*fakeStore{entries, products}}
	push := application.NewPush(uow, fixedClock{now}, &fakeUsers{}, []domain.Store{entries, products})

	_, err := push.Execute(context.Background(), user, application.PushInput{
		domain.Entries:  {payload("e1", now.Add(-time.Minute), "")},
		domain.Products: {payload("one-too-many", now.Add(-time.Minute), "")},
	})

	if !errors.Is(err, domain.ErrQuotaExceeded) {
		t.Fatalf("err = %v, want ErrQuotaExceeded", err)
	}
	if len(entries.user(user)) != 0 {
		t.Errorf("the entry of the refused push was kept: %v", entries.user(user))
	}
}

func TestPushCapsAreCountedPerUser(t *testing.T) {
	env := newPushEnv()
	for i := range limits.SyncEntriesMax {
		env.store.seed("someone-else", fmt.Sprintf("x-%d", i), now.Add(-time.Hour))
	}

	res := env.run(t, payload("mine", now.Add(-time.Minute), ""))

	if len(res.Rejected) != 0 || len(env.store.user(user)) != 1 {
		t.Fatalf("rows = %d, rejected = %v; want the push stored", len(env.store.user(user)), res.Rejected)
	}
}

// noCounter hides the Count method of the fake: a store without the optional Counter has no cap.
type noCounter struct{ domain.Store }

func TestPushOfAStoreWithoutACountIsNeverCapped(t *testing.T) {
	store := newFakeStore(domain.Entries, new(int64))
	seedMany(store, limits.SyncEntriesMax)
	push := application.NewPush(&fakeUOW{stores: []*fakeStore{store}}, fixedClock{now}, &fakeUsers{}, []domain.Store{noCounter{store}})

	_, err := push.Execute(context.Background(), user, application.PushInput{domain.Entries: {payload("new", now.Add(-time.Minute), "")}})

	if err != nil {
		t.Fatalf("err = %v, want a push of an uncapped collection to pass", err)
	}
}

func TestPushFailsWhenCountingFails(t *testing.T) {
	env := newPushEnv()
	env.store.countErr = errors.New("db down")

	_, err := env.push.Execute(context.Background(), user, application.PushInput{domain.Entries: {payload("new", now, "")}})

	if err == nil || errors.Is(err, domain.ErrQuotaExceeded) {
		t.Fatalf("err = %v, want a plain error that is not ErrQuotaExceeded", err)
	}
}
