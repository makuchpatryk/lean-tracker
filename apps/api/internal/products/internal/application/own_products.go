package application

import (
	"context"

	"example.com/lean-tracker/apps/api/internal/kernel/clock"
	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

// CreateOwn stores a new own product (FR-008).
type CreateOwn struct {
	repo  Repository
	clock clock.Clock
}

// NewCreateOwn returns the use case writing to repo and stamping rows from clk.
func NewCreateOwn(repo Repository, clk clock.Clock) *CreateOwn {
	return &CreateOwn{repo: repo, clock: clk}
}

// Execute validates the fields (FR-008) and stores a product owned by userID with the client-chosen id.
// is_shared is false unless the caller passes true (BR-009). Invalid fields return
// *domain.ValidationError and never reach the repository; a repeated barcode returns
// domain.ErrDuplicateBarcode.
func (u *CreateOwn) Execute(ctx context.Context, userID, id string, fields domain.Fields, shared bool) (domain.Product, error) {
	if err := domain.ValidateOwn(fields); err != nil {
		return domain.Product{}, err
	}
	p := domain.Product{
		ID: id, Source: domain.SourceOwn, OwnerID: userID, Fields: fields,
		IsShared: shared, UpdatedAt: u.clock.Now().UTC(),
	}
	if err := u.repo.Create(ctx, p); err != nil {
		return domain.Product{}, err
	}
	return p, nil
}

// UpdateOwn replaces the data of an own product.
type UpdateOwn struct {
	repo  Repository
	clock clock.Clock
}

// NewUpdateOwn returns the use case writing to repo and stamping rows from clk.
func NewUpdateOwn(repo Repository, clk clock.Clock) *UpdateOwn {
	return &UpdateOwn{repo: repo, clock: clk}
}

// Execute validates the fields, then replaces the product's data and sharing flag. Only the author may
// (BR-009): a product the caller cannot see returns domain.ErrNotFound, one they can see but did not
// create returns domain.ErrForbidden.
func (u *UpdateOwn) Execute(ctx context.Context, userID, id string, fields domain.Fields, shared bool) (domain.Product, error) {
	if err := domain.ValidateOwn(fields); err != nil {
		return domain.Product{}, err
	}
	p, err := editable(ctx, u.repo, userID, id)
	if err != nil {
		return domain.Product{}, err
	}
	p.Fields = fields
	p.IsShared = shared
	p.UpdatedAt = u.clock.Now().UTC()
	if err := u.repo.Update(ctx, p); err != nil {
		return domain.Product{}, err
	}
	return p, nil
}

// DeleteOwn soft-deletes an own product; diary entries keep their snapshot (BR-007).
type DeleteOwn struct {
	repo  Repository
	clock clock.Clock
}

// NewDeleteOwn returns the use case writing to repo and stamping rows from clk.
func NewDeleteOwn(repo Repository, clk clock.Clock) *DeleteOwn {
	return &DeleteOwn{repo: repo, clock: clk}
}

// Execute soft-deletes the product. Errors as in UpdateOwn.
func (u *DeleteOwn) Execute(ctx context.Context, userID, id string) error {
	if _, err := editable(ctx, u.repo, userID, id); err != nil {
		return err
	}
	return u.repo.SoftDelete(ctx, userID, id, u.clock.Now().UTC())
}

// editable returns the product if the user may change it: ErrNotFound when they cannot see it,
// ErrForbidden when they can but are not its author (BR-009). A private product of someone else is
// "not found", so its existence does not leak.
func editable(ctx context.Context, repo Repository, userID, id string) (domain.Product, error) {
	p, err := repo.Get(ctx, userID, id)
	if err != nil {
		return domain.Product{}, err
	}
	if !domain.CanEdit(p, userID) {
		return domain.Product{}, domain.ErrForbidden
	}
	return p, nil
}
