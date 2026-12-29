// Package userlock holds the one statement that serialises work on a user's rows, so the sync push and the
// account deletion cannot drift apart (task 17). It has no code of its own: each module runs the statement in
// its own transaction, and account does not import sync (ARCHITECTURE AD3).
package userlock

// SQL takes the per-user advisory lock until the transaction ends; $1 is the user id as text. Every sync push
// holds it for its whole transaction, and the account deletion takes it first: a push that is running finishes
// before the rows go, and one that starts later waits and then finds the account deleted, so no push can leave
// rows behind a deletion (BR-016). The first key names sync, so the lock cannot collide with the advisory
// locks of other features.
const SQL = `select pg_advisory_xact_lock(hashtext('lean-tracker/sync'), hashtext($1))`
