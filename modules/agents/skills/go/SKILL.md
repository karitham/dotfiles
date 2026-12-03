---
name: go
description: Idiomatic Go conventions and sharp edges. Use when writing, editing, or reviewing Go code. For general structure and cohesion, see software-architecture.
---

# Go

House rules and sharp edges for Go. For general cohesion, boundaries, and function design, see `software-architecture`.

## Errors

- Wrap errors with `fmt.Errorf("op %s: %w", arg, err)` when crossing package boundaries, naming the operation that failed.
- Inspect errors with `errors.Is` and `errors.As`; never compare error strings with `==`.
- Never discard an error with `_` without a comment stating why.
- Never `panic` on bad input; reserve panic for unrecoverable programming errors.

## Context and Boundaries

- Pass `ctx context.Context` as the first argument to functions that do I/O, call context-taking functions, or are request-scoped. Never store `Context` in a struct.
- Check `ctx.Err()` before expensive loops or work when cancellation matters.
- Reject missing required dependencies and nil nested pointers at the boundary before use.
- Check open/acquire errors before `defer f.Close()`; check `Close()` errors on writes where data loss matters.

## Ownership and Allocation

- Slices and maps share backing storage. Document when a function mutates caller-owned inputs; otherwise allocate independent copies. Treat inputs to retryable callbacks as immutable.
- Make `var` vs `make` explicit for slices, maps, and channels so nil vs empty semantics are clear.
- Use known output cardinality: allocate `make([]T, len(in))` and assign by index for 1:1 transforms; use `make([]T, 0, len(in))` with `append` when filtering or when length is unknown.
- Design useful zero values where practical and avoid stuttering the package name (`user.Data`, not `user.UserData`).

## Interfaces and Exports

- Define small 1-2 method interfaces at the consumer, not large interfaces in the producer package.
- Avoid `any` when a concrete type or small interface fits.
- Keep the exported surface minimal. Unexport helpers used only inside the package; treat every new export as a compatibility commitment.

## Concurrency

- Synchronize shared state with `sync.Mutex`, `sync.Map`, or channels. Replace cached entries wholesale instead of mutating shared structs.
- Pick the primitive by failure semantics: `golang.org/x/sync/errgroup.WithContext` when one failure cancels siblings; `sync.WaitGroup` when siblings finish independently. Pass the derived context into each goroutine.
- Every goroutine needs an owner and a shutdown path (`ctx.Done()` or `WaitGroup`); never leak goroutines.
- Serialize read-modify-write side effects with an atomic/conditional update or an idempotency key, not a local check.

## Structure, Comments, and Testing

- Separate logical blocks inside a function with blank lines. Do not split a function into trivial helpers solely to reduce a complexity metric.
- Interface comments on exported types and functions describe the contract (what, constraints, return values, errors), not the implementation.
- Use table-driven tests with `t.Run` and a `name` field; mark helpers with `t.Helper()`.
- Test pure logic with values and I/O edges with real integration helpers rather than mocks that restate setup. Include empty, single, many, and malformed cases.
- Sort output when order is part of the contract; use order-independent assertions when map iteration order is unspecified.
- Run `go vet` and `golangci-lint` before calling Go code complete.
