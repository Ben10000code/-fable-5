#!/usr/bin/env bash
# Send a message to the owner's Telegram. Usage: notify.sh "text"
set -euo pipefail
dir="$(cd "$(dirname "$0")/.." && pwd)"
set -a; source "$dir/.env"; set +a

curl -s "https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendMessage" \
  -d chat_id="${TELEGRAM_CHAT_ID}" \
  --data-urlencode text="${1:?usage: notify.sh \"text\"}" >/dev/null
echo "sent"
