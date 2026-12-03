---
name: software-architecture
description: Principles for designing and writing cohesive software — from domain types and module boundaries down to functions. Use before designing, writing, or modifying non-trivial code. Do not use for typo-level edits or diagnosis without implementation.
---

# Software architecture

Optimize for global cohesion and low concept count, not local cleverness or short functions.

## Global consistency first

- **Match the codebase before improving it.** Read sibling files and neighboring modules before choosing a pattern. A locally cleaner solution that introduces a second way to do the same thing raises concept count for every future reader.
- **Only diverge deliberately.** Break from an existing pattern only when it cannot express the requirement or is actively broken; if you introduce a better pattern, migrate its siblings or record the follow-up explicitly.

## Cohesion and module depth

- **Fewer concepts beats fewer lines.** One term per concept; no speculative flexibility.
- **Deep modules over shallow layers.** Prefer one module with a simple interface hiding real complexity over many thin wrappers, forwarding helpers, or single-behavior `Manager`/`Service`/`Validator` types.
- **Keep related logic together.** Do not split a function or module just to shorten it, hit a complexity metric, or separate mechanical steps. Extract a helper only when it names a real domain concept, enforces an invariant, or is reused.

## Before writing structural code

When introducing or altering a concept, boundary, or data representation:

1. Separate the invariants and distinct cases from the procedure.
2. Sketch the types and operation signatures first (no bodies), ruling out invalid states.
3. Prove one call site end to end before replicating across the rest. If a caller does not fit, fix the model instead of adding a one-off helper or interface.

## Data, invariants, and boundaries

- **Parse, don't validate.** Convert untrusted input into a valid type at the earliest boundary that knows enough to reject it.
- **Behavior lives with the data it protects.** Put invariant checks and state transitions in the module that owns the type so callers cannot bypass rules. Name domain operations (`order.Cancel()`), not field edits.
- **Each context owns its model.** Translate external, vendor, transport, and storage schemas at the boundary; never leak them inward.
- **Effects at boundaries.** Keep I/O, clocks, randomness, and process state at explicit edges so decisions are testable with values instead of mocks — without shattering straight-line glue into tiny pure/impure wrappers.
- **Plans as values when warranted.** Represent intended work as data when it needs to be inspected, transformed, retried, or tested without I/O. For ordinary straight-line orchestration, direct control flow is simpler.
- **Failure policy lives with the dependency.** Retries, timeouts, and circuit breakers belong in the module that owns the dependency; retryable writes are idempotent.
- **Designed for deletion.** Evolve public interfaces additively. Remove dead code in the same task, or give shims and flags an owner and expiry.

## Functions and style

- **Guard early.** Return on errors and edge cases first; no `else` after a return. Happy path stays left.
- **Fail explicitly.** Return failures in the signature, preserve cause and context, and never swallow errors.
- **Straight-line code.** Prefer clear, direct code over dense one-liners. Keep scopes narrow and avoid mutating caller-owned data unexpectedly.
- **Names carry the design.** Name what, not how; include units (`timeoutMs`); booleans read as questions; disclose side effects in the name.
- **Comments explain why.** State invariants, constraints, and non-obvious reasons. Delete commented-out code.

These are defaults. Repository and language conventions override them.
