#!/bin/bash
# Runs ai-review against a throwaway repo with a stub `gemini`, so no quota is used.
set -euo pipefail
script="$(cd "$(dirname "$0")/.." && pwd)/bin/ai-review"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

mkdir "$tmp/stub" "$tmp/repo"
printf '#!/bin/bash\necho "$2"\n' > "$tmp/stub/gemini"; chmod +x "$tmp/stub/gemini"
export PATH="$tmp/stub:$PATH"

cd "$tmp/repo"
git init -q && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m init

out=$("$script" gemini)
[ "$out" = "No changes to review." ] || { echo "FAIL: clean repo"; exit 1; }

echo hello > new_file.txt
out=$("$script" gemini "round 1 notes")
grep -q "new_file.txt" <<<"$out" || { echo "FAIL: untracked file missing from diff"; exit 1; }
grep -q "round 1 notes" <<<"$out" || { echo "FAIL: notes not passed"; exit 1; }

"$script" nope >/dev/null 2>&1 && { echo "FAIL: unknown reviewer accepted"; exit 1; }

echo "OK"
