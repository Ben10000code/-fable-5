#!/usr/bin/env bash
# Print new Telegram messages from the owner since the last call (one per line),
# and append them to workspace/inbox_log.md so nothing is lost if a cycle dies.
set -euo pipefail
dir="$(cd "$(dirname "$0")/.." && pwd)"
set -a; source "$dir/.env"; set +a

offset_file="$dir/.telegram_offset"
offset=$(cat "$offset_file" 2>/dev/null || echo 0)

resp=$(curl -s "https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/getUpdates?offset=$((offset + 1))&timeout=0")

msgs=$(echo "$resp" | jq -r --arg chat "$TELEGRAM_CHAT_ID" \
  '.result[] | select(.message.chat.id == ($chat | tonumber)) | .message.text // empty')

if [ -n "$msgs" ]; then
  {
    echo ""
    echo "## $(date -u +%Y-%m-%dT%H:%M:%SZ) — from owner"
    echo "$msgs"
  } >>"$dir/workspace/inbox_log.md"
  echo "$msgs"
fi

new_offset=$(echo "$resp" | jq -r '.result | last | .update_id // empty')
[ -n "$new_offset" ] && echo "$new_offset" >"$offset_file" || true
