#!/bin/bash
# Symlinks (not copies) so edits in this repo take effect immediately.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"

pi_prompts="${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}/prompts"
mkdir -p ~/.local/bin ~/.claude/commands ~/.gemini/commands "$pi_prompts"
ln -sfn "$here/bin/ai-review"                   ~/.local/bin/ai-review
ln -sfn "$here/commands/claude/review-loop.md"   ~/.claude/commands/review-loop.md
ln -sfn "$here/commands/gemini/review-loop.toml" ~/.gemini/commands/review-loop.toml
# Pi templates use the same $ARGUMENTS markdown as Claude Code.
ln -sfn "$here/commands/claude/review-loop.md"   "$pi_prompts/review-loop.md"

echo "Installed. Missing CLIs:"
for c in claude agy pi; do command -v "$c" >/dev/null || echo "  - $c"; done
