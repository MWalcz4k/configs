---
name: go-idioms
description: >
  House rules for writing Go in our services. Load when working with .go files
  or Go projects. Triggers: go.mod, interface design, error handling, context
  usage, naming conventions, layering, dependencies, logging, or asking about
  Go patterns.
license: MIT
compatibility: opencode
---

# Go: House Rules

Standard Go idioms (Effective Go) are assumed. This lists what we decided, or
what goes wrong. **The repo's `AGENTS.md` wins** where it differs.

If [house.local.md](house.local.md) exists next to this file, read it too: it
names the in-house libraries and current exceptions.

## Layers

`infra` → `app` → `domain`, wired in `cmd/<component>/main.go`.

- `domain`: entities, value objects, sentinel errors. Standard library only, no
  `bson` or `json` tags.
- `app` (in new code `internal/app`, not `internal/application`):
  - `<Action>UseCase` in `<action>_use_case.go` is an entry point, called by an
    adapter: an API request, a broker event, a periodic job.
  - `<Name>Service` in `<name>_service.go` is an internal building block, called
    by use cases and other services, never by `infra`.
- `infra`: handlers, subscribers, jobs, repositories, clients. Handlers call use
  cases, never services or repositories.

## Dependencies

- Look for an in-house library first.
- If none covers it and the need is small, write a small package in
  the project's `pkg/`, with tests and no imports from `internal/`, instead of
  adding an external dependency.
- Suggest an external one only when it's big or risky to get right yourself
  (drivers, protocols, crypto). Ask before adding it.

## Errors

- Wrap with `%w` and context in every layer:
  `fmt.Errorf("creating user: %w", err)`. `%v` hides the cause
  from `errors.Is`, and `errorlint` rejects it.
- In `infra`, translate driver and transport errors that callers react to into
  `domain` sentinels. Nothing above `infra` checks a driver error.
- Sentinels live in an `errors.go` per package, one per condition. Map them to
  gRPC/HTTP statuses in one place in the handler, with a generic internal error
  for the rest.

## Types and interfaces

- Declare interfaces in the package that uses them, in its `interfaces.go`, and
  keep them small.
- Give IDs their own type (`domain.UserID`), and use domain types when a
  function takes several parameters of the same basic type.
- Validate in `domain` constructors and at the use case entry point.
- Inject the clock and ID generator. No `time.Now()` or `uuid.New()` in code
  under test.
- `context.Context` is the first parameter of every I/O method, never a struct field.

## Logging

- Injected `*slog.Logger`, no package-level logger, structured `snake_case` keys, durations
  with an `_ms` suffix.
- No logging in `domain`. No secrets or personal data in logs.
- Expected errors aren't logged at Error level.

## Runtime

- Every goroutine has an owner that stops it. Jobs and workers use the shutdown
  context, not `context.Background()`, and finish on SIGTERM.
- Every external call has a timeout.
- MongoDB: never create indexes from code. Document them, and check that every
  new query, including ones a library runs for you, has an index.

## Comments

Code explains itself. Comment only what it can't show: legacy behaviour, an
outside constraint, a surprising "why". Exported identifiers get a doc comment
where the linter or the repo asks for one. This is for code you write: don't
strip comments from an existing repo.
