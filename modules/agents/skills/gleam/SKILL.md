---
name: gleam
description: "Idiomatic Gleam, including lustre, wisp, and mist. Use when writing, editing, or reviewing Gleam code. For general structure and cohesion, see software-architecture."
---

# Gleam

Gleam idioms, modern API shapes, and BEAM/Wisp/Lustre rules. For general cohesion and module design, see `software-architecture`.

## Types, Result, and Option

- Model closed sets as custom types with variant-specific data on the variant that needs it; match exhaustively without hiding variants behind `_`.
- Make validated domain values `pub opaque type` with a `Result`-returning `parse` constructor.
- Return `Result` with a custom error type at application boundaries; `Result(_, Nil)` is fine for low-level primitives where the caller adds context.
- Use `Option` for stored fields and arguments where absence is not an error; stay consistent with package convention for find-style lookups.
- Never use `let assert` on external input, decodes, or dict lookups in production. It is fine in tests with literal fixtures or on a locally proven invariant (use `panic as "..."` for unreachable branches).
- Use `echo` for ad-hoc debug printing and remove it before commit.

## Control Flow, Pipelines, and Imports

- Prefer `case True -> ... False -> ...` and `use <- bool.guard(when:, return:)` over `if`.
- Put the pipeline subject first, use `_` capture for non-first positions, and do not nest pipelines inside calls.
- Thread fallible chains with `use x <- result.try(...)`; keep the right-hand side of `use` a plain call.
- Use labelled arguments (and `name:` shorthand) when two parameters share a type; keep the pipeline subject first.
- Keep value imports qualified (`list.map`); import types unqualified with `{type Option}` when the type is the subject. Alias modules only on collision.

## Decoders

Use `gleam/dynamic/decode` (not deprecated `dynamic.field`):

    fn user_decoder() -> decode.Decoder(User) {
      use name <- decode.field("name", decode.string)
      use tags <- decode.optional_field("tags", [], decode.list(decode.string))
      decode.success(User(name:, tags:))
    }

- Compose `decode.field`, `decode.optional_field` (prefer a default over bare `optional` when sensible), `decode.list`, `decode.one_of`, and `decode.success`.
- Lift opaque-type `parse` constructors into decoders with `decode.then`.
- Match on `decode.run`'s `Result`; never `let assert` it on external data.

## Targets and FFI

- Use `@target(erlang)` and `@target(javascript)` for platform differences rather than runtime branching.
- Provide both targets or a Gleam fallback for dual-target packages; BEAM-only packages may use `@external(erlang, ...)` alone.
- Validate external return values before wrapping them in opaque types; never leak external types into the core.
- Mark cross-module internal helpers `@internal` and list internal modules under `internal_modules` in `gleam.toml`.

## OTP and Concurrency

- Own mutable state in actors via `gleam/otp/actor` builder style: `actor.new(init) |> actor.on_message(handle) |> actor.start`.
- Merge user and unexpected messages with `process.new_selector() |> process.select_other(...) |> process.merge_selector(sel)`.
- Use declarative `supervision.ChildSpecification` (`OneForOne`, `OneForAll`, `RestForOne`) and `factory_supervisor` for dynamic children. Every spawned process needs an owner and a shutdown path.

## Wisp and Lustre

- Model wisp middleware as `fn(Request, fn(Request) -> Response) -> Response` invoked with `use <-`; short-circuit with `use <- bool.guard` or `bool.lazy_guard`.
- Model Lustre effects as data (`Effect` with `batch` and `map`), not side-effecting callbacks, so tests assert on the data.
- At framework boundaries, `Result(_, Response)` or `Error(Nil)` is acceptable when the error maps directly to an HTTP response.

## Testing, Docs, and Tooling

- Name `gleeunit` tests with `_test` in `test/`; use `should.equal` or `assert`.
- Prefer `wisp/simulate` and Lustre's `simulate`/query DSL over hand-built request/DOM fixtures.
- Document modules with `////` and public types/functions with `///`.
- Run `gleam format`, `gleam check`, and `gleam test` before calling Gleam code complete.
