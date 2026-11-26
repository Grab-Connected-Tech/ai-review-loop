# ai-review-loop

Automates the "one AI writes, another AI reviews, repeat" loop between Claude Code and Google Antigravity CLI (`agy`), using the subscriptions you already have (no API keys).

## Setup

1. Install and log in to both CLIs with your subscription accounts (`claude`, `agy`). Run `agy` once interactively to sign in; headless runs reuse that login.
2. `./install.sh`
3. In any git repo, commit or stash first, then:
   - Claude Code: `/review-loop <task>` (Antigravity reviews)
   - Per-task overrides, in any order before the task: `/review-loop reviewer=claude rounds=8 <task>`
     (`reviewer` defaults to the other CLI; `rounds` defaults to 5)
   - Override for a whole session: start the CLI with `AI_REVIEWER=<name>` and/or `AI_REVIEW_MAX_ROUNDS=<n>`.

When the worker first runs `ai-review`, allow that command permanently so the loop doesn't stop for approval each round.

## Architecture

```
 you ── /review-loop <task> ──▶ WORKER CLI (Claude Code)
                                   │  1. implements the task
                                   │  2. runs shell: ai-review <reviewer> "<task>" "<notes>"
                                   ▼
                              bin/ai-review
                                   │  git add -N . ; git diff HEAD
                                   │  builds review prompt (task + diff + prior-round notes)
                                   ▼
                              REVIEWER CLI (agy -p / claude -p), headless
                                   │  findings with file:line, or "LGTM"
                                   ▼
                              WORKER judges each finding: fix or reject (with reason)
                                   └── repeat until LGTM, or ai-review replies STOP (round cap)
```

### Components

| File | Installed to | Role |
|---|---|---|
| `bin/ai-review` | `~/.local/bin/ai-review` | Provider-agnostic reviewer. Collects the diff, builds the prompt and dispatches to a reviewer CLI. The only place that knows about specific providers. |
| `commands/claude/review-loop.md` | `~/.claude/commands/` | Loop instructions for Claude Code as worker. Default reviewer: agy. |
| `commands/gemini/review-loop.toml` | `~/.gemini/commands/` | Same loop with Gemini CLI as the worker. Default reviewer: claude. Inactive: Gemini CLI no longer accepts consumer (AI Pro/Ultra) logins. Kept for when an Antigravity worker command is added. |
| `install.sh` | | Symlinks the files above, so edits here go live immediately. |
| `test/check.sh` | | Self-check using a stub reviewer (no quota used). |

### Design decisions

- **CLIs, not MCP and not desktop apps.** Every vendor ships a headless CLI that uses the subscription login and can read the repo. A shell script is enough. MCP would only be worth adding to reach desktop chat apps, which can't see the repo anyway.
- **The worker decides.** The reviewer only reports findings. The worker that has the full context accepts or rejects each one and gives reasons. This matches the manual flow ("if it agrees with the findings").
- **The reviewer sees the original task**, so it checks for missing or misunderstood requirements, not just bugs in the lines that changed.
- **Notes between rounds.** Earlier findings and decisions go back to the reviewer, so a rejected point isn't raised again every round.
- **The round cap is enforced by the script, not the model.** `ai-review` keeps a counter in `.git/ai-review-round`. Past `AI_REVIEW_MAX_ROUNDS` (default 5), it refuses to call the reviewer and replies `STOP`, so a worker that ignores its instructions still can't spend quota forever. The counter resets on `LGTM`, at the cap, or after 60 minutes idle.
- **Diff is `git diff HEAD` plus intent-to-add**, so new untracked files are reviewed too. Commit before starting so the diff contains only this task.

### Adding a provider (e.g. OpenAI Codex)

1. Add a line to the `case` in `bin/ai-review`: `codex) cmd=(codex exec) ;;`
2. Optionally add a worker command for that CLI (Codex: `~/.codex/prompts/review-loop.md`, the same text as the Claude one) and a matching `ln` line in `install.sh`.

### History

- **2026-11-26:** Gemini CLI stopped accepting Google AI Pro/Ultra sign-ins (consumer tiers were retired on 2026-06-18, and users are sent to Antigravity). The reviewer moved from `gemini -p` to `agy -p`. Antigravity as a *worker* (its own `/review-loop` command) isn't set up yet.

### Known limits

- The diff is passed as an argument. macOS caps arguments at about 1 MB, so a huge diff fails with "argument list too long". Switch to stdin if that happens.
- `git add -N .` marks untracked files as intent-to-add in the index. It's harmless and respects `.gitignore`. Undo it with `git reset <file>` if needed.
- Each round uses quota from both subscriptions.
