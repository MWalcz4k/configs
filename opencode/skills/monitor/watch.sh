#!/usr/bin/env bash
# Polls check() until the deadline. Exits 0 when the time is up, 1 on an alert,
# 2 when the check keeps failing, failed in the last round, or a gap ran into
# the deadline, 64 on a bad setting. Copy it and replace check().
#
#   INTERVAL=60 MINUTES=110 bash watch.sh >> watch.log 2>&1
set -uo pipefail

INTERVAL="${INTERVAL:-60}"
MINUTES="${MINUTES:-110}"      # keep it below the harness's background limit
MAX_FAILURES="${MAX_FAILURES:-3}"

for v in "$INTERVAL" "$MINUTES" "$MAX_FAILURES"; do
  if ! [[ $v =~ ^[1-9][0-9]*$ ]]; then
    echo "INTERVAL, MINUTES and MAX_FAILURES must be whole numbers above 0, got '$v'" >&2
    exit 64
  fi
done
if ((INTERVAL >= MINUTES * 60)); then
  echo "INTERVAL (${INTERVAL}s) must be shorter than MINUTES (${MINUTES}m)" >&2
  exit 64
fi

# Print the current numbers (no output counts as a failed check), then return:
#   0  healthy
#   1  alert condition met
#   2  could not check (empty result, auth error, timeout)
# Wrap network calls in `timeout 30`: a hung call would silently stop the watch.
check() {
  echo "check() is not implemented"
  return 2
}

log() { printf '%s %s\n' "$(date -u +%FT%TZ)" "$*"; }

deadline=$((SECONDS + MINUTES * 60))
failures=0
total_failures=0
round=0
gap_total=0

while ((SECONDS < deadline)); do
  round=$((round + 1))
  started_at=$SECONDS
  output=$(check 2>&1)
  status=$?
  if ((status == 0)) && [[ -z $output ]]; then
    status=2
    output="no output"
  fi
  case "$status" in
    0) failures=0; log "round=$round OK $output" ;;
    1) log "round=$round ALERT $output"; exit 1 ;;
    *)
      failures=$((failures + 1))
      total_failures=$((total_failures + 1))
      log "round=$round CHECK FAILED ($failures/$MAX_FAILURES) $output"
      if ((failures >= MAX_FAILURES)); then exit 2; fi
      ;;
  esac
  sleep "$INTERVAL"
  # 60s covers a slow check; more means the laptop slept or the check hung.
  late=$((SECONDS - started_at - INTERVAL))
  if ((late > 60)); then
    gap_total=$((gap_total + late))
    log "GAP round $round ended ${late}s late"
  fi
done

log "finished after $round rounds, $total_failures failed, ${gap_total}s of gaps"
if ((failures > 0 || round == 0 || SECONDS < deadline || late > 60)); then exit 2; fi
