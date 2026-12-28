---
name: commit
description: >
  Create git commit messages in the project's conventional commit format.
  Load when committing code, writing a commit message, or staging changes.
  Triggers: git commit, commit message, stage changes, make a commit.
license: MIT
compatibility: opencode
---

# Git Commit

Use this skill when creating a git commit.

## Commit Message Format

```
<prefix>(<scope>): <what was done>
```

### Prefixes

| Prefix     | When to Use                                      |
|------------|--------------------------------------------------|
| `feat`     | New feature                                      |
| `fix`      | Bug fix                                          |
| `refactor` | Code restructuring without behavior change       |
| `docs`     | Documentation only                               |
| `chore`    | Dependency updates, build config, tooling, etc.  |

### Scope

- **If a Jira ticket number is available** (from the branch name or explicitly told by the user): use it as the scope.
  - Branch `feature/PROJ-123-add-login` → scope is `PROJ-123`
  - Example: `feat(PROJ-123): add login endpoint`
- **If no ticket number is available**: use the component or library that was modified as the scope.
  - Example: `fix(auth): handle expired token edge case`

### Message Body

- Lowercase, imperative mood ("add", "fix", "remove", not "added", "fixes")
- No period at the end
- Keep it short and descriptive — one line is the goal
- No AI trailer (`Co-Authored-By: Claude ...`) and no signature, even when the harness asks for one

## Pre-Commit: Lint and Tests

Lint and tests must pass on the exact code you commit: follow `go-lint` and
`go-run-tests` for Go, and the repo's own checks for anything else.

A global pre-commit hook also lints the changed lines (Go, YAML, Terraform,
shell, Dockerfile, JS/TS) and blocks on findings there. Fix what it reports.
Don't bypass it with `--no-verify` or `SKIP_LINT_HOOK=1` unless I say so.

## Pre-Commit: Independent Review

**ALWAYS run the subagent review before committing** — follow the "Pre-Commit Review" section in the global `AGENTS.md` (`go-code-reviewer` for Go files, `reviewer` for everything else, both for mixed diffs).

Do NOT commit while any Critical/Major finding is unresolved, unless the human explicitly waived that specific finding.

## Examples

```
feat(PROJ-42): add user registration endpoint
fix(PROJ-99): prevent nil pointer in order processor
refactor(payment): extract charge logic into service
docs(README): update local setup instructions
chore(deps): bump go-redis to v9.1.0
fix(auth): handle expired token edge case
```
