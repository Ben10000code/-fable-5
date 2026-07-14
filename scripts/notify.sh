#!/usr/bin/env bash
# Send a message to the owner's Telegram. Usage: notify.sh "text"
set -euo pipefail
dir="$(cd "$(dirname "$0")/.." && pwd)"
set -a; source "$dir/.env"; set +a

resp=$(curl -s -m 15 "https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendMessage" \
  -d chat_id="${TELEGRAM_CHAT_ID}" \
  --data-urlencode text="${1:?usage: notify.sh \"text\"}")

# Fail loudly if the owner didn't actually get the message.
echo "$resp" | jq -e '.ok == true' >/dev/null || { echo "notify FAILED: $resp" >&2; exit 1; }
echo "sent"
