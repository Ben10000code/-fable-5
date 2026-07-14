#!/usr/bin/env bash
# 24/7 loop: wake Claude, let it work one cycle, persist state, sleep, repeat.
# Run by systemd (agent.service) as the non-root "agent" user.
set -uo pipefail
cd "$(dirname "$0")"

if [ ! -f ./.env ]; then
  echo "FATAL: .env missing (cp .env.example .env and fill it in)" >&2
  exit 1
fi
set -a
source ./.env
set +a

INTERVAL="${HEARTBEAT_INTERVAL_SECONDS:-2700}"
CYCLE_TIMEOUT="${CYCLE_TIMEOUT_SECONDS:-3000}"
LIMIT_BACKOFF="${LIMIT_BACKOFF_SECONDS:-3600}"
MODEL="${CLAUDE_MODEL:-sonnet}"
mkdir -p logs

while true; do
  ts=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  log="logs/cycle-$(date -u +%Y%m%d-%H%M%S).log"
  echo "$ts cycle start (model=$MODEL)" >>logs/supervisor.log

  (
    cd workspace &&
    timeout "$CYCLE_TIMEOUT" claude -p "$(cat ../HEARTBEAT.md)" \
      --model "$MODEL" \
      --dangerously-skip-permissions
  ) >"$log" 2>&1
  code=$?
  echo "$ts cycle end exit=$code" >>logs/supervisor.log

  # Persist state even if the cycle died midway; the repo is the flight recorder.
  git add -A >/dev/null 2>&1
  git commit -qm "cycle $ts (exit $code)" >/dev/null 2>&1
  git push -q origin HEAD >/dev/null 2>&1 || echo "$ts push failed" >>logs/supervisor.log

  sleep_for="$INTERVAL"
  if [ "$code" -ne 0 ] && grep -qiE 'rate limit|usage limit|out of (credit|usage)|overloaded' "$log"; then
    sleep_for="$LIMIT_BACKOFF"  # out of tokens: nap until the usage window resets
    echo "$ts usage-limited, sleeping ${sleep_for}s" >>logs/supervisor.log
  fi
  sleep "$sleep_for"
done
