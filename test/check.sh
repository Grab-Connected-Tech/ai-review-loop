#!/bin/bash
# Runs ai-review against a throwaway repo with a stub `gemini`, so no quota is used.
set -euo pipefail
script="$(cd "$(dirname "$0")/.." && pwd)/bin/ai-review"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

mkdir "$tmp/stub" "$tmp/repo"
# Stub echoes the prompt it was given, or $STUB_OUT if set.
printf '#!/bin/bash\necho "${STUB_OUT:-$2}"\n' > "$tmp/stub/gemini"; chmod +x "$tmp/stub/gemini"
export PATH="$tmp/stub:$PATH"
fail() { echo "FAIL: $1"; exit 1; }

cd "$tmp/repo"
git init -q && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m init

[ "$("$script" gemini t)" = "No changes to review." ] || fail "clean repo"

echo hello > new_file.txt
out=$("$script" gemini "add a greeting file" "round 1 notes")
grep -q "new_file.txt" <<<"$out" || fail "untracked file missing from diff"
grep -q "round 1 notes" <<<"$out" || fail "notes not passed"
grep -q "add a greeting file" <<<"$out" || fail "task not passed"
"$script" gemini >/dev/null 2>&1 && fail "missing task accepted"
grep -q "round 1/5" <<<"$out" || fail "default cap should be 5"

"$script" nope t >/dev/null 2>&1 && fail "unknown reviewer accepted"
AI_REVIEW_MAX_ROUNDS=abc "$script" gemini t >/dev/null 2>&1 && fail "non-numeric cap accepted"

# Cap: rounds 2 and 3 run, round 4 is refused, then the counter starts over.
export AI_REVIEW_MAX_ROUNDS=3
"$script" gemini t >/dev/null; "$script" gemini t >/dev/null
grep -q "^STOP" <<<"$("$script" gemini t)" || fail "cap not enforced"
grep -q "round 1/3" <<<"$("$script" gemini t)" || fail "counter not reset after cap"

# LGTM resets the counter.
STUB_OUT="LGTM" "$script" gemini t >/dev/null
grep -q "round 1/3" <<<"$("$script" gemini t)" || fail "counter not reset after LGTM"

echo "OK"
