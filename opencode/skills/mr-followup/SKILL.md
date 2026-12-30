---
name: mr-followup
description: >
  Look after open GitLab merge requests: judge and address review comments,
  reply to every thread, fix failing pipelines, rebase, and re-check. Load when
  asked to address or check MR comments, babysit an MR, get my open MRs ready,
  or rebase them. Triggers: "check MR comments", "address the comments",
  "babysit the MR", "there's a new comment", "rebase my MRs".
license: MIT
compatibility: opencode
---

# MR Follow-up

Take an MR from "has comments / red / behind" to "waiting only on a human".
Committing, pushing and replying on my own MRs needs no confirmation here.
Merging does, unless I said so in the request. The AGENTS.md pre-commit review
and message signature still apply.

## 1. Read the state

```bash
P=<url-encoded project path>; I=<iid>
glab api "projects/$P/merge_requests/$I?include_diverged_commits_count=true" \
  | jq '{title, draft, detailed_merge_status, diverged_commits_count, pipeline: .head_pipeline.status}'

# Unresolved threads: id, who opened it, who spoke last, file, text
glab api "projects/$P/merge_requests/$I/discussions?per_page=100" --paginate \
  | jq -r '.[] | select(any(.notes[]; .resolvable and (.resolved | not)))
      | [.id, .notes[0].author.username, .notes[-1].author.username,
         (.notes[0].position.new_path // "-"), .notes[0].body] | @json'
```

Read the whole thread, not just the first note. Plain comments that aren't
resolvable threads count too: list them with `.../notes`.

## 2. Judge each comment

Read the code and the purpose of the MR before deciding. Reviewers, bots
included, are sometimes wrong. Verify the claim, then pick one:

- **Valid:** fix it.
- **Wrong, or not worth it:** change nothing, and reply with the reason and the evidence.
- **Valid but out of scope:** say so in the reply, and tell me what the follow-up would be.
- **Needs a decision on design, contract or behaviour:** don't guess. Ask me, with your recommendation.

## 3. Fix and push once

- If the reviewer is still posting, wait until the MR has been quiet for about
  10 minutes, so one push covers everything.
- Work on the MR's branch from a fresh fetch, and rebase onto the target branch
  in the same push. In a stack, rebase every branch above it too.
- A flaky test gets fixed at the root cause, not retried.
- Lint, test, review, commit, `git push --force-with-lease`.

## 4. Reply to every thread

Fixing without answering isn't done. After the push, reply in each thread, in
one or two sentences: what changed and in which commit, or why nothing did.

```bash
jq -n --arg body "$REPLY" '{body: $body}' > "$TMPDIR/reply.json"
glab api "projects/$P/merge_requests/$I/discussions/<discussion_id>/notes" \
  --input "$TMPDIR/reply.json" -H "Content-Type: application/json"
```

- Reply in the existing thread. Never open a new one for the same point.
- Resolve threads opened by bots or by us
  (`glab api -X PUT "projects/$P/merge_requests/$I/discussions/<id>?resolved=true"`).
  Leave a human's thread for them to resolve.
- If the change makes the title or description wrong, update it, including the
  win and shipping risk scores.

## 5. Re-check before reporting

Run step 1 again after the pipeline finishes. The target branch moves and new
comments arrive while you work, and a push can reset approvals.

Report one line per MR: comments fixed / answered / waiting for me, commits
behind, pipeline, approvals, and what it still needs from whom.
