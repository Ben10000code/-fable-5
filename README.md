# Autonomous Business Agent — Starter Kit

One cheap VPS, one Claude Max subscription, one Telegram bot. The agent wakes up
every ~45 minutes, works one focused cycle, records everything in git, earns
through Stripe, and sends you one report a day. You spend 5 minutes a day
answering its questions.

The goal: **revenue > burn rate** (tokens + server + startup costs).

## How it works

```
 systemd ──▶ supervisor.sh (infinite loop)
               │  every cycle:
               │  1. claude -p "$(cat HEARTBEAT.md)"   ← one work session
               │  2. git commit + push                  ← flight recorder
               │  3. sleep 45 min (60+ if rate-limited)
               ▼
            workspace/
               CLAUDE.md   ← constitution: rules, budget, escalation policy
               MEMORY.md   ← everything it remembers between cycles
               TODO.md     ← its own prioritized task queue
               LEDGER.md   ← every cent in and out
               reports/    ← daily reports (also sent to your Telegram)
```

The agent has no memory between cycles except what it writes to these files.
That is a feature: the git history is a complete, replayable audit trail of the
whole experiment.

## The economics (the bar to beat)

| Item                          | Cost              |
|-------------------------------|-------------------|
| Claude Max 5x subscription    | $100 / mo         |
| VPS (Hetzner CX22, 4 GB)      | ~$4–8 / mo        |
| Domain (.xyz, first year)     | ~$1               |
| Starting capital (virtual card) | $25 one-time    |
| **Monthly bar to beat**       | **~$105 / mo**    |

A $20 Pro plan cannot feed a 24/7 agent — it exhausts its 5-hour usage windows
after roughly an hour of agent work and hits weekly caps midweek. Max 5x is the
realistic floor; Max 20x ($200/mo) removes most throttling but raises the bar
to ~$210/mo.

## Human setup day (~1 hour, one time)

Some things legally or practically require a human: identity verification,
payment onboarding, accepting terms of service. Do these once, then get out of
the way.

1. **VPS**: Hetzner CX22 (4 GB RAM, ~$4–5/mo), Ubuntu 24.04. Any 4 GB VPS
   works; 4 GB matters because the agent uses a headless Chromium.
2. **Telegram bot**: talk to `@BotFather`, create a bot, save the token. Send
   your new bot a message, then open
   `https://api.telegram.org/bot<TOKEN>/getUpdates` to read your `chat.id`.
3. **Stripe**: create the account (KYC — must be you), then make a
   **restricted key**: write access to Products, Prices, Payment Links;
   read access to Balance and Charges. Never give it the full secret key.
4. **Domain**: `.xyz` at Porkbun, **~$1 first year** (Spaceship sells it
   ~$0.95 if you'd rather). Turn **auto-renew OFF** — renewal is ~$13/yr and
   is a month-11 decision, not a default. WHOIS privacy is free. Point DNS at
   Cloudflare (free) so one API token covers DNS, hosting, and inbound email.
5. **Email**: Resend (free tier) for sending from the domain; Cloudflare Email
   Routing to forward inbound mail to an inbox the agent can read.
6. **Virtual card**: Privacy.com / Revolut disposable card, **hard limit $25**.
   This is the agent's entire spending money, and its rules cap any single
   autonomous purchase at $5.
7. **GitHub**: fine-grained PAT scoped to this repo (contents: read/write) so
   the supervisor can push the audit trail.
8. **Hosting**: nothing to buy. Cloudflare Pages/Workers' free tier allows
   commercial use; Vercel's free Hobby plan does not (a ToS trap that forces a
   $20/mo upgrade). The Cloudflare token from step 4 covers hosting too.
9. **Claude auth**: on your own machine run `claude setup-token`, copy the
   token. This bills your Max subscription, not per-token API pricing.
10. On the VPS as root:
    ```bash
    git clone <this-repo> /tmp/kit && bash /tmp/kit/provision.sh <repo-clone-url-with-PAT>
    cp /home/agent/business/.env.example /home/agent/business/.env  # then fill it in
    chown agent:agent /home/agent/business/.env && chmod 600 /home/agent/business/.env
    sudo -u agent /home/agent/business/scripts/selftest.sh   # every line PASS or SKIP?
    systemctl start agent
    ```
    `selftest.sh` live-checks each key (and sends you a Telegram test message)
    so broken credentials cost zero tokens to discover.

## Primitives granted (everything else is reachable from these)

| Capability        | Service                    | Why it's enough                          |
|-------------------|----------------------------|------------------------------------------|
| Receive money     | Stripe restricted key      | Payment links can sell anything digital  |
| Spend money       | Virtual card, $25 hard cap | Bounded worst case                       |
| Public identity   | Domain + Resend + inbox    | Sign up for services, talk to customers  |
| Ship products     | Cloudflare Pages + GitHub  | Free tier allows commercial use          |
| No-API services   | Playwright + Chromium      | Anything with only a web UI              |
| Research          | Claude Code web search     | Built in                                 |
| Owner channel     | Telegram bot               | Reports out, steering in, approvals      |
| Phone (optional)  | Twilio number              | SMS-gated signups; else you relay codes  |

## Your 5 minutes a day

- **09:00 UTC**: the agent sends a report to Telegram — revenue, spend, what
  shipped, and at most 3 "decisions needed".
- You reply in the same chat. Whatever you write is read at the start of the
  next cycle and outranks everything else in the queue.
- Ad-hoc pings arrive only when it's blocked: a purchase over $10, an SMS
  verification code, or something irreversible. Answering these fast is the
  highest-leverage thing you do.

## Design choices and failure modes

- **Burst-and-sleep loop, not a always-on process.** Subscription limits reset
  in 5-hour windows; a stuck or chatty agent starves itself. Cycles are capped
  at 50 minutes (`timeout`), and the supervisor sleeps an extra hour when it
  sees a rate-limit error.
- **Amnesia is handled in files, not context.** Every cycle starts fresh and
  reads MEMORY/TODO/LEDGER first. If it didn't write it down, it never happened.
- **Drift is handled by the constitution + daily steering.** CLAUDE.md contains
  the hard rules; your one prompt a day is the course correction.
- **`--dangerously-skip-permissions` is acceptable here only because** the VPS
  is disposable, the agent runs as a non-root user, every credential is scoped
  and revocable, and total spendable money is $25. Never run this way on a
  machine you care about.
- **KYC walls are real.** Stripe, banks, some platforms require a human. The
  constitution tells the agent to queue those as decisions for you, not to
  fake its way through.
- **Platform ToS are real.** Many platforms prohibit automated accounts. The
  constitution forbids spam, undisclosed botting, and ToS violations — both
  because it's right and because bans kill distribution permanently.

## Tuning

Edit `.env`:

- `HEARTBEAT_INTERVAL_SECONDS` — 2700 (45 min) default, sized for Max 5x.
  On Max 20x, 1200–1800 is fine.
- `CLAUDE_MODEL` — `sonnet` default for the main loop (limits stretch ~5x
  further than opus). The agent can escalate single hard decisions itself with
  `claude --model opus -p "..."`.
- `CYCLE_TIMEOUT_SECONDS` — kills runaway cycles.

## Troubleshooting

- `journalctl -u agent -f` shows the supervisor; `logs/cycle-*.log` holds each
  cycle's full transcript; `logs/supervisor.log` is the one-line-per-cycle index.
- Keys acting up? Re-run `sudo -u agent ./scripts/selftest.sh` any time.
- Cycles exiting instantly: almost always auth — test with
  `sudo -u agent claude -p "say ok"`.
- "usage-limited, sleeping" in supervisor.log is normal: the plan's 5-hour
  window is spent and the loop naps an hour, then resumes.
- Pause: `systemctl stop agent`. Resume: `systemctl start agent`. Nothing is
  lost — all state lives in git.
- Worst case is bounded by construction: the card caps total spend at $25 and
  every credential is scoped and revocable.

## Honest odds

Most public experiments like this lose money on the business and make it back
on the content. The highest-probability paths for a zero-marginal-cost agent:
digital products sold via Stripe payment links, tiny paid tools/APIs, and paid
open-source bounty work. Distribution, not production, is the bottleneck — the
agent can build ten products a week; getting ten strangers to look at one is
the hard part. Judge it over 60–90 days, not a week.
