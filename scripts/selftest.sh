#!/usr/bin/env bash
# Pre-flight check: verify every primitive BEFORE starting the agent, so no
# tokens are burned discovering a broken key. Run as the agent user:
#   ./scripts/selftest.sh
set -uo pipefail
dir="$(cd "$(dirname "$0")/.." && pwd)"

pass=0; fail=0; skip=0
ok()   { echo "PASS  $1"; pass=$((pass + 1)); }
bad()  { echo "FAIL  $1"; fail=$((fail + 1)); }
none() { echo "SKIP  $1 (not configured yet)"; skip=$((skip + 1)); }

if [ -f "$dir/.env" ]; then
  set -a; source "$dir/.env"; set +a
  ok ".env present"
else
  bad ".env missing (cp .env.example .env and fill it in)"
  echo; echo "passed=$pass failed=$fail skipped=$skip"; exit 1
fi

command -v jq >/dev/null   && ok "jq installed"   || bad "jq missing (apt-get install -y jq)"
command -v node >/dev/null && ok "node installed" || bad "node missing"
command -v claude >/dev/null \
  && ok "claude CLI installed ($(claude --version 2>/dev/null | head -1))" \
  || bad "claude CLI missing (npm install -g @anthropic-ai/claude-code)"

if [ -n "${CLAUDE_CODE_OAUTH_TOKEN:-}${ANTHROPIC_API_KEY:-}" ]; then
  ok "model auth configured"
else
  bad "no CLAUDE_CODE_OAUTH_TOKEN or ANTHROPIC_API_KEY set"
fi

# Telegram — required: it's the owner channel.
if [ -n "${TELEGRAM_BOT_TOKEN:-}" ] && [ -n "${TELEGRAM_CHAT_ID:-}" ]; then
  if curl -sf -m 15 "https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/getMe" >/dev/null \
     && "$dir/scripts/notify.sh" "selftest: hello from the agent box" >/dev/null 2>&1; then
    ok "telegram bot + owner chat (check your phone for the test message)"
  else
    bad "telegram send failed (token, chat id, or network)"
  fi
else
  bad "TELEGRAM_BOT_TOKEN / TELEGRAM_CHAT_ID not set (required)"
fi

if [ -n "${STRIPE_SECRET_KEY:-}" ]; then
  curl -sf -m 15 -u "${STRIPE_SECRET_KEY}:" https://api.stripe.com/v1/balance >/dev/null \
    && ok "stripe key valid" || bad "stripe key rejected"
else none "stripe"; fi

if [ -n "${RESEND_API_KEY:-}" ]; then
  curl -sf -m 15 -H "Authorization: Bearer ${RESEND_API_KEY}" https://api.resend.com/domains >/dev/null \
    && ok "resend key valid" || bad "resend key rejected"
else none "resend"; fi

if [ -n "${CLOUDFLARE_API_TOKEN:-}" ]; then
  curl -sf -m 15 -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
    https://api.cloudflare.com/client/v4/user/tokens/verify >/dev/null \
    && ok "cloudflare token valid" || bad "cloudflare token rejected"
else none "cloudflare"; fi

git -C "$dir" ls-remote origin >/dev/null 2>&1 \
  && ok "git remote reachable (audit trail can push)" \
  || bad "git remote unreachable (check the PAT in the clone URL)"

if ls -d "${PLAYWRIGHT_BROWSERS_PATH:-$HOME/.cache/ms-playwright}"/chromium*/ >/dev/null 2>&1; then
  ok "chromium installed for playwright"
else
  bad "chromium missing (npx playwright install chromium)"
fi

echo
echo "passed=$pass failed=$fail skipped=$skip"
[ "$fail" -eq 0 ]
