---
name: go-lint
description: >
  Run and fix Go lint checks after changing Go code. Use when editing .go files,
  go.mod, or Go tooling; triggers include lint, golangci-lint, gofmt, go vet,
  and static analysis.
license: MIT
compatibility: opencode
---

# Go: Linting

After changing Go code, tests included, lint before running tests. Fix every
finding your change caused, then rerun the same command until it's clean.

## Which command

1. The repo's `AGENTS.md` or `Makefile` defines a lint command (`make lint`): use it.
2. Otherwise:

```bash
git fetch origin
GOTOOLCHAIN=local golangci-lint run --build-tags=integration,component \
  --new-from-merge-base=origin/<default> ./...
```

Files behind a build tag you don't pass are silently skipped: add any other tag
your change touches.

Most of our repos have no lint config of their own. That doesn't mean "no
linter": golangci-lint then picks up `~/.golangci.yml`, a copy of the shared
config CI uses. **Never fall back to only `gofmt` and `go vet`** because a repo
has no config. Check which one applies with `golangci-lint config path`.

- `GOTOOLCHAIN=local` avoids "export data version ... is greater than maximum
  supported version", which appears when `go.mod` pulls a newer toolchain.
- Never lint a repo with another repo's `.golangci.yml`. Those are often stale
  copies, and that has already produced a false "0 issues".
- CI may pin a newer shared config than your copy. If CI reports something you
  didn't see, compare the versions, and tell me if `~/.golangci.yml` is behind.
- If the linter can't run at all, say so, run `gofmt -d .` and `go vet ./...`
  (also with `-tags=integration`), and report lint as **not run**.

## Rules

- Only fix findings on code this change touched. Mention pre-existing ones;
  don't fix them, and don't call the repo clean if they exist.
- Don't suppress linters or weaken the config to make a change pass unless I
  ask. A justified `//nolint:<linter> // reason` is fine for a false positive.
- Don't apply `--fix` for rules that change behaviour (`errorlint`,
  `protogetter`) without reading each change.
- Don't install tools without my approval.
