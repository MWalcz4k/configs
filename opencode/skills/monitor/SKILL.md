---
name: monitor
description: >
  Watch a deploy, rollout, job, script, metrics, logs or pipeline over time and
  report problems as they happen. Load when asked to monitor, watch, keep an
  eye on, or "let me know when/if" something changes. Triggers: "monitor
  metrics", "monitor for an hour", "watch the script", "tell me immediately if
  something is wrong", "is it still erroring".
license: MIT
compatibility: opencode
---

# Monitoring

A watch that silently isn't running is worse than no watch: I act as if
someone is looking. Every rule here exists because a past watch failed that way.

If [access.local.md](access.local.md) exists next to this file, read it first:
it says how to reach prod metrics and logs.

## 1. Agree on the watch

Work these out yourself, and state them in one line before you start:

- **Signals:** metrics *and* logs, for the thing itself and for what it feeds
  (a consumer, a third-party API, the database).
- **Baseline:** the same signals before the change. Without one you can't call
  a number bad.
- **Alert condition:** concrete, e.g. "5xx above 0.5% for 5 min, any crashloop".
- **End time**, in UTC. If I gave none: 1 hour.

## 2. Prove the check works

Run the check once in the foreground before looping it. It must print real
numbers from the real target. An empty result, no matching series or an auth
error is a **broken check**, never "healthy".

Prove the alert and stop conditions too: run them against data where they
should fire (a past failure, a lowered threshold). For GitLab pipelines, read
the MR's `head_pipeline.status`. Don't compare SHAs: merged-results pipelines
never match the branch head. After a push, wait for a new `head_pipeline.id`
first, or you'll read the previous run.

## 3. Run it

Copy [watch.sh](watch.sh) and write a `check` function, or follow the same rules:

- Run it with `bash`, not zsh: zsh doesn't split `$var` into words.
- Each round has three outcomes: OK, ALERT, or CHECK FAILED. A check that prints
  nothing counts as failed. Repeated failures, a failure in the last
  round, or a gap that runs into the deadline end the watch with an error, so a
  lost VPN or expired login reaches me.
- It exits on an alert, because the exit is what wakes you up.
- It logs every round with a UTC timestamp, and a GAP line when a round starts
  late (the laptop slept).

Background commands have a time limit (Claude Code: 30 min by default, 2 h at
most). Set it explicitly, make the script finish before it, and start the next
segment when it exits. Don't rely on scheduled wake-ups alone.

In T3 Code, call `t3_background_wait` for the task before ending the turn, and
use `watch_pull_request` for MRs instead of polling.

After starting, read the log and confirm that the second round ran. Then tell
me the watch is live, until when, and that it stops if the laptop sleeps, the
VPN drops or the app restarts.

## 4. When it wakes you

- **Alert:** tell me first, in one or two lines with the numbers, then investigate.
- **Check failed:** fix it, restart it, and tell me which period nobody covered.
- **Segment over:** check the log for gaps, then start the next one.

Don't act on production (scale, restart, roll back) unless I allowed that action.

## 5. Always report at the end

Even when nothing happened:

- the period actually covered, in UTC, including gaps
- the numbers against the baseline
- anything odd that didn't cross the alert condition
- that all background tasks are stopped
