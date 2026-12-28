---
name: renovate-mrs
description: >
  Process open Renovate merge requests for every repo my team owns (via
  CODEOWNERS), plus those where I'm a reviewer: verify each MR
  builds/lints/tests, fix flaky tests at the root cause, rebase, autonomously
  commit/push/approve/merge the safe ones, ask me only for risky ones, then
  summarise which repos need releasing. Triggers: "renovate MRs", "process
  renovate", "merge renovate", "dependency update MRs", "review renovate MRs".
license: MIT
compatibility: opencode
---

# Renovate MR Sweep

Work through every open Renovate MR my team owns, one at a time. Workspace:
`~/workspace` (one directory per repo, named after the project's last path
segment). Do NOT use go workspaces or vendor.

Read [team.local.md](team.local.md) next to this file first: it has the GitLab
group, the team's path, the repos to skip, and the known blockers. If it
doesn't exist, ask me for the group and team path.

## Approval policy (overrides global "ask before merging")

For this skill only, I pre-approve committing, pushing (`--force-with-lease`),
approving and merging **safe** MRs. Do it without asking. Renovate owns these
branches, but you may commit and push to them.
Pre-approval covers commit/push/approve/merge only — the AGENTS.md
Pre-Commit Review still runs before every commit.

**Safe (auto: commit, push, approve, merge):**
- Patch/minor bumps of modules, packages, Docker base images, CI images, tools.
- Go toolchain **patch and minor** bumps (e.g. `1.24.3` → `1.24.5`,
  `1.24` → `1.25`), including `go`/`toolchain` directive changes.
- Branch changes limited to: rebase, lock file regeneration (`go.mod`/`go.sum`
  via `go mod tidy`, re-applied `go get`), lint autofixes with no behaviour change.
- Flaky-test fixes touching only test files / test helpers.
- **Major bumps** (`/vN`, "to vN", v0.x minors), including the code changes they
  need, when *all* of this holds:
  - you read the changelog or migration notes, and nothing in them changes
    behaviour we rely on
  - the code changes only adapt to the new API
  - integration or component tests exercise the affected paths against the real
    dependency (mocked unit tests don't count); add the missing test if it's cheap
  - the pre-commit review has no open Critical/Major finding
- Deleting the branch of a redundant MR (see below) — Renovate recreates it if needed.
- Always requires: local checks green (or the CI-pass shortcut) and pipeline `success`.

**Risky (STOP and ask me before merging):**
- A major bump that misses any condition above.
- Behaviour changes in production code, or changes to API/event contracts,
  config, migrations, or stored data.
- Release notes mention breaking changes, changed defaults or security-behaviour
  changes that affect us — even on a minor/patch.
- Merging applies to production by itself (Terraform, cluster or edge config),
  unless the plan or diff preview shows no change.
- Merge conflicts not limited to lock files or import paths.
- Anything you're not sure about. When in doubt, it's risky.

When asking, show: the bump, its **win** and **shipping risk** scored separately
(per AGENTS.md "MR Triage"), why it's risky, the diff, check results.
Scoring is only for MRs you ask me about.
Options: **Approve & merge**, **Fix it** (then re-verify and ask again),
**I'll fix it manually**, **Skip this MR**, **Redundant – delete branch**.
Finish the safe MRs first and collect the questions for the end.

## Prerequisites

- `glab` authenticated (`glab auth status`). Username: `glab api user | jq -r .username`.
- `jq` installed.

## 1. List MRs

```bash
bash <this skill's directory>/list-mrs.sh <group> <team-path> <repo-to-skip>...
```

It finds every repo whose CODEOWNERS names the team, adds every repo with a
Renovate MR where I'm a reviewer, drops archived repos and the ones to skip
(named on stderr), and prints
`mine|team, project id, iid, reference, draft|-, languages, title`. It takes up
to 3 minutes. If it exits non-zero, the list is incomplete: fix that first,
don't conclude there are no MRs.

**Order:** `mine` before `team`; within each, security fixes first, then Go
toolchain bumps, then the rest.

**Scope:** every language except Java. Leave Java/Maven repos alone and list
them as skipped. For non-Go repos, use the repo's own build, lint and test
commands where the steps below name Go ones.

**Repos the team only partly owns** (shared monorepos, infra repos): handle an
MR only if I'm a reviewer, or if the team owns the files it changes. An MR
waiting for another team's code owner is blocked, not ours to push through:

```bash
glab api "projects/<id>/merge_requests/<iid>/approval_state" \
  | jq -c '.rules[] | select(.rule_type == "code_owner")
      | {name, approved, eligible: [.eligible_approvers[].username]}'
```

Skip drafts unless the only thing missing is a rebase or a failing check. Skip
the known blockers from `team.local.md` after a quick check that they still
hold. Add new blockers there and remove solved ones.

Show the list to me as a table (repo, MR, title) and track each MR as a todo.
Process same-repo MRs back-to-back; after merging one, the others in that
repo usually need a rebase.

**Batching: work on at most 3 repos at a time.** Take the next 3 repos (with
all their MRs), fully finish them (verify, push, pipeline, merge — asking me
only for risky ones — or skip), and only then start the next batch of up to 3. Never verify or run
tests for more than 3 repos in one go.

## 2. Ensure repos are cloned

For each project path, `dir=$(basename "$project_path")` (never name a
zsh variable `path`: it overwrites `PATH`). Match against existing repos by
`origin` URL (a dir may have a different name). If missing:

```bash
git clone git@gitlab.com:<project-path>.git ~/workspace/<dir>
```

## 3. Per MR loop

### a. Check out & rebase

```bash
cd ~/workspace/<dir>
git status --porcelain            # if dirty: STOP and ask me (never stash/discard silently)
git fetch origin
git checkout -B <source_branch> origin/<source_branch>
git rebase origin/<target_branch>  # target is usually master
```

On conflicts in lock/sum files (`go.sum`, `package-lock.json`, `pnpm-lock.yaml`):
take the target side, then regenerate: `go mod tidy` for Go, the repo's own
package manager for the others. Conflicts in import paths: re-apply the bump's import change. Other conflicts: ask me.
Careful: taking the whole target-side `go.mod` also drops the Renovate bump
itself. Instead reset to `origin/<target_branch>`, re-apply the bump with
`go get <module>@<version>` + `go mod tidy`, and commit with the MR title.

### b. Verify it works

**CI-pass shortcut:** if the branch needed no rebase/changes and the MR's
pipeline is `success`, skip local build/lint/tests and go straight to
approve & merge. Run local checks only when the pipeline failed, the branch
had to be rebased/fixed locally, or the bump is a major version.

For Go (Makefile targets first), load `go-lint` and `go-run-tests` skills.
Run `go build ./...`, `go mod tidy` (must leave no diff), lint, tests.

Also check the MR pipeline: `glab ci status -b <source_branch>` or
`glab api projects/<id>/merge_requests/<iid> | jq .head_pipeline.status`.

For **major** bumps (title contains `to v<N>` with a new major, e.g. module
`/v2`, mongo-driver v2): read the changelog/migration notes,
grep the code for broken APIs, and expect code changes.

### c. Failures

Classify the needed fix per the **Approval policy**:
- Safe fix (tidy, lint autofix, flaky test, API adaptation covered by tests) →
  apply, re-verify, commit, push without asking.
- Risky fix → summarise the error, propose the fix, and ask me (options from the
  Approval policy).

### Flaky tests — FIX, never just re-run

**Re-running a pipeline/job to get it green is NOT acceptable.** Every flaky
test hit while working on these MRs (locally or in CI, related to the bump or
not) must be fixed at the root cause in the same sweep. Don't use
`glab ci retry` / "Retry" as a solution; at most use a re-run to *confirm*
flakiness.

If a test fails intermittently (passes on re-run, or the failure is unrelated
to the dependency bump — timing, ordering, shared state, races, ports, time.Now):

1. Confirm flakiness: `go test -run '^TestName$' -count=20 -race ./pkg/...`.
2. Find the root cause and fix it properly (sync instead of `time.Sleep`,
   `t.Parallel()` isolation, deterministic ordering, `t.Cleanup`, fake clocks).
   Don't just add retries, bump timeouts blindly, or skip/`t.Skip` the test.
3. Re-run with `-count=20 -race` to prove it's stable, then lint.
4. Commit it **into the Renovate branch** as a separate commit (no approval
   needed if it only touches test code; if the root cause is in production
   code, ask me first) (`commit` skill style, e.g. `test(<pkg>): fix flaky TestX`)
   and push with `--force-with-lease`. Fixing a flaky test is fine even if
   it's unrelated to the bump.
5. Note it in the final summary (column "Extra fixes").

### Redundant MRs

If an MR is redundant (already applied on master, superseded by a newer
Renovate MR, stale digest, etc.), **do NOT close the MR** — Renovate treats a
closed MR as "ignore this update forever". Instead delete the source branch, no
confirmation needed; GitLab closes the MR automatically and Renovate recreates
it later if still relevant:

```bash
git push origin --delete <source_branch>
# or: glab api -X DELETE "projects/<id>/repository/branches/$(jq -rn --arg b <source_branch> '$b|@uri')"
```

### d. Push

Only if the branch changed (rebase or fixes):

```bash
git push --force-with-lease origin <source_branch>
```

Commit fixes using the `commit` skill style (e.g. `fix(deps): adapt to <pkg> vX`).
Note `head_pipeline.id` before pushing: right after a push the MR can still show
the previous, green pipeline. Wait for a new ID, then until that one is `success`. Failed pipeline → back to step c (flaky job → fix it,
don't retry it).

### e. Approve & merge

Check mergeability:

```bash
glab api projects/<id>/merge_requests/<iid> \
  | jq '{detailed_merge_status, has_conflicts, pipeline: .head_pipeline.status}'
```

Only if `detailed_merge_status == "mergeable"` (or `not_approved` before
approval) and pipeline `success`. Safe → merge immediately without
asking. Risky → only after my explicit "Approve & merge":

```bash
glab mr approve <iid> -R <project-path>
glab mr merge <iid> -R <project-path> --remove-source-branch --yes
```

Use squash only if the project requires it (`squash_option` = `always`/`default_on`).
If not mergeable (needs other approvals, blocked discussions, etc.) record the
reason and move on. Then check out the default branch and
`git pull --ff-only`.

## 4. Release summary

At the end, for every repo where at least one MR was merged, check unreleased
changes:

```bash
git fetch --tags origin
last=$(git describe --tags --abbrev=0 origin/<default> 2>/dev/null)
git log --oneline ${last:+$last..}origin/<default>
```

Output:

```
## Merged
| Repo | MR | Title | Auto / Approved by me | Extra fixes (flaky tests etc.) |

## Needs release
| Repo | Last tag | Commits since tag | Notes (major bump / lib vs service) |

## Skipped / blocked
| Repo | MR | Reason (incl. "archived") |

## Skipped (Java)
| Repo | MR |
```

Flag shared libraries separately — releasing them triggers follow-up Renovate MRs
in consumers.
