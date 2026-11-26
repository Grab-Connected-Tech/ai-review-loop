#!/bin/bash
# Symlinks (not copies) so edits in this repo take effect immediately.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"

mkdir -p ~/.local/bin ~/.claude/commands ~/.gemini/commands
ln -sfn "$here/bin/ai-review"                   ~/.local/bin/ai-review
ln -sfn "$here/commands/claude/review-loop.md"   ~/.claude/commands/review-loop.md
ln -sfn "$here/commands/gemini/review-loop.toml" ~/.gemini/commands/review-loop.toml

echo "Installed. Missing CLIs:"
for c in claude gemini; do command -v "$c" >/dev/null || echo "  - $c"; done
