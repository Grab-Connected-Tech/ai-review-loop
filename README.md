<div align="center">

# 🔁 review-loop

**One AI writes the code. Another AI reviews it. They go back and forth until the reviewer says LGTM.**

The review step runs automatically, using the subscriptions you already pay for. No API keys.

![shell](https://img.shields.io/badge/shell-bash-4EAA25?logo=gnubash&logoColor=white)
![Claude Code](https://img.shields.io/badge/worker-Claude%20Code-D97757)
![Antigravity](https://img.shields.io/badge/reviewer-Antigravity%20CLI-4285F4?logo=google&logoColor=white)
![License: MIT](https://img.shields.io/badge/license-MIT-blue)

</div>

---

## 🤔 The problem

A single AI coding assistant tends to miss its own blind spots: an empty list that crashes, a requirement that slipped, an edge case QA will find in five minutes. A second model with different training catches a lot of these.

The manual version of that works, but it's tedious:

```
Claude does the task ─▶ copy diff ─▶ paste to Gemini ─▶ copy review ─▶ paste to Claude
        ▲                                                                    │
        └──────────── Claude fixes what it agrees with ◀────────────────────┘
                         ...repeat until clean, by hand
```

**review-loop removes the copy-paste.** You type one command and get back finished work plus a table of what the reviewer found, what was fixed and why anything was rejected. That means fewer tickets bounced back from QA.

## ✨ What you get

- **📋 Task-aware reviews.** The reviewer sees the original task, not just the diff, so it flags missing requirements as well as bugs.
- **🧠 The worker decides.** The AI that did the work judges each finding: it fixes what it agrees with and explains what it rejects. The reviewer never edits code.
- **🛑 A hard stop.** The round limit (default 5) is enforced by the script, not the model, so the loop can't run forever even if a model ignores its instructions.
- **🗒️ Memory between rounds.** Earlier findings and decisions go back to the reviewer, so it doesn't repeat points that were already settled.
- **🧾 A commit trail.** The worker commits each step with a message saying what changed and why. Good work from earlier rounds can't be lost, and `git log` shows exactly what each round changed. Round numbers never appear in your history.
- **🔌 Easy to extend.** Adding a new AI CLI is one line.
- **💳 Uses your subscriptions.** Each CLI signs in with its own subscription. No API keys, no per-token billing.

## 🚀 Quick start

### 1. Install a CLI

Any one is enough: it does the work and, in a separate read-only session, the review. Install more to have a different model review.

| CLI | Install | Sign in |
|---|---|---|
| **Claude Code** | `curl -fsSL https://claude.ai/install.sh \| bash` | run `claude` once |
| **Antigravity** | see [antigravity.google](https://antigravity.google) | run `agy` once |
| **pi** | see [pi.dev](https://pi.dev) | run `pi`, then `/login` |
| **Codex** | `npm i -g @openai/codex` | run `codex`, then sign in with ChatGPT |
| **opencode** | `curl -fsSL https://opencode.ai/install \| bash` | `opencode auth login` |

> The Claude Code **VS Code extension** can be the worker without the `claude` CLI, but the review needs a CLI: install `claude` too, or any other one above.

### 2. Install review-loop

```bash
curl -fsSL https://raw.githubusercontent.com/Grab-Connected-Tech/review-loop/main/install.sh | bash
```

This clones the repo to `~/.local/share/review-loop` (set `REVIEW_LOOP_DIR` to change it) and runs its installer. Running it again pulls the latest version. To work on review-loop itself, clone it anywhere and run `./install.sh` from there.

The installer finds the AI CLIs on your machine, lets you pick which ones get `/review-loop` and which one reviews by default, and sets the round limit. It *symlinks* files into `~/.local/bin` and each CLI's command or skill folder (see [Components](#components)), so any edit in this repo takes effect immediately, and offers to add `~/.local/bin` to your `PATH`. Run it again any time to change your choices.

- `./install.sh --yes`: no questions. Sets up every installed CLI and keeps your current defaults.
- `./install.sh --uninstall`: removes everything it added.

### 3. Use it

Start from a clean working tree: the loop refuses to start if there are uncommitted changes, so the review covers only this task. Then, in Claude Code (terminal or VS Code), Antigravity, pi or opencode:

```
/review-loop add retry with exponential backoff to the payment webhook handler
```

In Codex, skills start with `$`: `$review-loop add retry ...`

The first time Claude runs `ai-review`, choose **always allow** so later rounds don't stop to ask for permission.

### 4. Watch the reviewer live (optional)

In a terminal at the project root:

```bash
tail -f .git/ai-review.log
```

You'll see each file the reviewer opens and its review as it's written:

```
===== round 1/5 · agy · 20:58:39 =====
→ read_file {"Path":".../.git/ai-review.diff"}
→ read_file {"Path":".../m.py"}
Findings:
1. m.py:2: Unhandled empty list (ZeroDivisionError) ...
```

## 🎛️ Options

Put options before the task, in any order:

```
/review-loop rounds=3 fix the date parsing bug
/review-loop reviewer=claude fix the date parsing bug
/review-loop reviewer=claude rounds=8 refactor the invoice exporter
/review-loop reviewer=pi model=openai/gpt-5.1 fix the date parsing bug
```

| Option | Default | What it does |
|---|---|---|
| `reviewer=NAME` | picked at install (`agy`) | Which CLI reviews: `agy`, `claude`, `pi`, `codex` or `opencode` |
| `model=NAME` | the CLI's own default | Reviewer model, passed as `--model` (e.g. `sonnet`, `openai/gpt-5.1`, `sonnet:high` for pi) |
| `rounds=N` | picked at install (`5`) | Maximum review rounds before the loop stops |

**Machine defaults** live in `~/.config/review-loop/config`, written by the installer. **Per-project defaults** go in environment variables, for example in Claude Code settings (`.claude/settings.local.json`); they override the config file. Per-task options override both.

```json
{ "env": { "AI_REVIEWER": "claude", "AI_REVIEW_MODEL": "opus", "AI_REVIEW_MAX_ROUNDS": "3" } }
```

### pi as worker and reviewer

pi can do both sides. Run `pi` (pick the worker model with `pi --model ...` or Ctrl+P), then:

```
/review-loop reviewer=pi model=openai/gpt-5.1 add retry to the webhook handler
```

The reviewer runs as a separate, session-less `pi -p` with read-only tools (`read`, `grep`, `find`, `ls`), so it can't edit the code. Pick a reviewer model from a different vendor than the worker's to get a real second opinion. To make pi the default reviewer, pick it in `./install.sh`.

Reviews have no time limit. The worker runs each review in the background and, about every 2 minutes, tells you in one line what the reviewer is doing, read from `.git/ai-review.log`. If a review fails or is stopped, the loop ends and reports that round as unreviewed rather than continuing without a review.

## 🎬 What a run looks like

```
You:     /review-loop make avg() return the average of a list of numbers

Claude:  [implements: return sum(xs) / len(xs)]

[review round 1/5]  ← Antigravity
  - m.py:2: avg([]) raises ZeroDivisionError. Guard empty input.

Claude:  agrees → raises ValueError on empty list

[review round 2/5]  ← Antigravity
  LGTM

| Finding                     | Result | Reason |
|-----------------------------|--------|--------|
| ZeroDivisionError on []     | fixed  |        |
```

## 🏗️ How it works

```mermaid
flowchart TD
    U([You]) -- "/review-loop task" --> W["🧑‍💻 Worker: Claude Code<br/>implements the task"]
    W -. "ai-review start, before any change<br/>(records the base commit)" .-> S
    W -- "commits, then<br/>ai-review agy 'task' 'notes'" --> S["⚙️ bin/ai-review<br/>• refuses uncommitted work<br/>• writes .git/ai-review.diff (base..HEAD)<br/>• and .git/ai-review.delta.diff (since last review)<br/>• builds prompt: commits + task + notes<br/>• enforces round cap"]
    S -- "agy -p / claude -p" --> R["🔍 Reviewer (headless)<br/>reads diff + repo"]
    R -- "findings or LGTM" --> W
    W -- "fix and commit what it agrees with,<br/>reject the rest with reasons" --> S
    S -- "STOP at round cap" --> W
    W -- "summary table" --> U
```

### Components

| File | Installed to | Role |
|---|---|---|
| [`bin/ai-review`](bin/ai-review) | `~/.local/bin/ai-review` | Reviewer gateway: collects the committed changes, builds the prompt, enforces the round cap and calls the reviewer CLI. **The only file that knows about specific providers.** |
| [`commands/claude/review-loop.md`](commands/claude/review-loop.md) | `~/.claude/commands/`, `~/.pi/agent/prompts/`, `~/.config/opencode/commands/` | `/review-loop` for Claude Code, pi or opencode as worker |
| [`commands/skills/review-loop/`](commands/skills/review-loop/SKILL.md) | `~/.gemini/config/skills/`, `~/.agents/skills/` | The same loop as a skill, for Antigravity or Codex as worker |
| [`commands/gemini/review-loop.toml`](commands/gemini/review-loop.toml) | `~/.gemini/commands/` | Same loop for Gemini CLI as worker. *Inactive*: Gemini CLI no longer accepts AI Pro/Ultra logins (see [History](#-history)). |
| [`install.sh`](install.sh) | | Interactive setup: links the chosen workers and writes `~/.config/review-loop/config` |
| [`test/check.sh`](test/check.sh) | | Self-check with a stand-in reviewer (uses no quota) |

### The reviewer prompt

The reviewer receives this every round:

```
You are a strict senior reviewer. The author was given the task below and committed this work (oldest first):
  a1b2c3d Keep the close button visible when the request panel scrolls
  e4f5a6b Add horizontal scroll to the requests table when a panel is open

Read the whole change from .git/ai-review.diff (N lines; if it is long, read it in parts until you have seen all of it).
The commits made since your last review, with their messages and diffs, are in .git/ai-review.delta.diff (M lines).
Read them too, and check that findings the author says were fixed really are.        ← round 2 onwards
Check that:
1. The change fully accomplishes the task: flag any requirement that is missing, partial, or misunderstood.
2. It has no bugs, missed edge cases, regressions or anything QA would bounce.
You may read other files in the repo for context. List concrete findings with file:line.
If nothing is worth changing, reply with exactly: LGTM

TASK:            <your task>
Already discussed in earlier rounds:  <previous findings + decisions>
```

`.git/ai-review.diff` is the whole task (`base..HEAD`); `.git/ai-review.delta.diff` is what changed since the last review. Both are written to files rather than placed in the prompt, so its size has no limit and the reviewer reads it with its own file tools. It lives inside `.git`, so it's never committed.

To change what reviewers focus on (security, performance, house style), edit this prompt in [`bin/ai-review`](bin/ai-review).

### Design decisions

- **CLIs, not MCP or desktop apps.** Every vendor ships a headless CLI that signs in with your subscription and can read the repo, so a shell script is enough. MCP would only help reach desktop chat apps, which can't see your code anyway.
- **The worker commits; the script enforces it.** `ai-review` refuses to review uncommitted changes and tells the worker to commit with a message that says what changed and why. The worker, not the script, writes the messages, because it knows what it did.
- **The cap is enforced by the script, not the model.** `ai-review start` writes the base commit to `.git/ai-review-state`, and each round appends the commit it reviewed. The round number comes from that file, not a timer, so a long fix between rounds never resets it. Only the next `ai-review start` does. It lives inside `.git`, so it's never committed.
- **No time limit; progress updates instead.** A big review can legitimately take a long time, so it's never cut off. The worker starts `ai-review` in the background with its output in `.git/ai-review.out`, checks `.git/ai-review.log` about every 2 minutes and tells you what the reviewer is doing. `ai-review` always ends its output with `[ai-review finished]`, so the worker knows when the review is complete. An empty or failed review is reported as such, never passed off as a clean one.
- **Live progress without noise.** `agy` streams events (`--output-format stream-json`). `ai-review` turns them into readable lines in `.git/ai-review.log` and hands the worker only the final review. `pi`, `codex` and `opencode` stream the same way (`--mode json`, `--json`, `--format json`). Reviewers are read-only: `claude` and `pi` get only read tools, `codex exec` runs in its read-only sandbox and `opencode` uses its `plan` agent. `agy` has no read-only mode that still answers in print mode (`--mode plan` stops at a plan), so it relies on the prompt. Reviewer errors also go to the log, and a review that fails doesn't use up a round. With `claude` as the reviewer, the log fills in at the end of the round instead of live.
- **Always runs from the repo root.** Wherever the worker calls it from, `ai-review` switches to the git root first, so the reviewer sees the whole project and no new file is missed.

## 🔌 Adding another AI

1. **As a reviewer:** add a branch to the `case` in `run_reviewer` in [`bin/ai-review`](bin/ai-review) that runs the CLI headless and read-only and prints only its final reply (`claude)` is the one-line example), and add the name to the list of allowed reviewers. Then use `/review-loop reviewer=NAME ...`.
2. **As a worker (optional):** add a row to the arrays at the top of `install.sh`, pointing at `commands/claude/review-loop.md` (a `$ARGUMENTS` command) or `commands/skills/review-loop` (a skill).

## 🧪 Testing

```bash
./test/check.sh
```

This runs `ai-review` against a throwaway repo with a stand-in reviewer. It covers refusing a dirty start and uncommitted work, the full and since-last-review diffs, passing the task and notes, rejecting bad input, the round cap, the reset on `ai-review start`, failed reviews (not passed off as reviews, and retryable), amended commits, read-only reviewer flags, and the installed defaults.

## ⚠️ Known limits

- A very large diff (tens of thousands of lines) may exceed what the reviewer model can hold in context at once, so its review of that task gets shallower. Split huge tasks.
- Every round uses quota from the worker's and the reviewer's subscriptions.

## 📜 History

- **2026-11-26:** Gemini CLI stopped accepting Google AI Pro/Ultra sign-ins (consumer tiers were retired on 2026-06-18; users are sent to Antigravity). The reviewer moved from `gemini -p` to `agy -p`.
- **2026-11-28:** `/review-loop` is installed as an Antigravity skill, so `agy` can be the *worker* too (reviewer defaults to `claude`).
- **2026-11-28:** Added Codex and opencode as reviewers and workers.

## 📄 License

[MIT](LICENSE) © 2026 Abhilash Reddy
