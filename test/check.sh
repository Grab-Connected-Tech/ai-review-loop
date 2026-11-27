#!/bin/bash
# Runs ai-review against a throwaway repo with a stub `agy`, so no quota is used.
set -euo pipefail
script="$(cd "$(dirname "$0")/.." && pwd)/bin/ai-review"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

mkdir "$tmp/stub" "$tmp/repo"
# Stub speaks agy's stream-json: streams and returns the prompt it was given, or $STUB_OUT if set.
cat > "$tmp/stub/agy" <<'EOF'
#!/bin/bash
r="${STUB_OUT-${@: -1}}"
jq -cn --arg r "$r" '{event:"step_update",step_update:{step_type:"agent_response",state:"ACTIVE",text_delta:$r}},
                     {event:"result",result:{response:$r}}'
EOF
# Stub speaks pi's --mode json and records its args, to check read-only tools and --model.
cat > "$tmp/stub/pi" <<'EOF2'
#!/bin/bash
echo "$*" > "$STUB_ARGS"
r="${STUB_OUT-${@: -1}}"
jq -cn --arg r "$r" '{type:"tool_execution_start",toolName:"read",args:{path:"x"}},
  {type:"message_update",assistantMessageEvent:{type:"text_delta",delta:$r}},
  {type:"message_end",message:{role:"assistant",content:[{type:"text",text:$r}]}}'
EOF2
chmod +x "$tmp/stub/agy" "$tmp/stub/pi"
export STUB_ARGS="$tmp/pi-args"
export PATH="$tmp/stub:$PATH"
fail() { echo "FAIL: $1"; exit 1; }

cd "$tmp/repo"
git init -q && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m init

[ "$("$script" agy t)" = "No changes to review." ] || fail "clean repo"

# Called from a subfolder, a new file at the repo root must still be reviewed.
mkdir sub && echo hello > new_file.txt
out=$(cd sub && "$script" agy "add a greeting file" "round 1 notes")
grep -q "new_file.txt" .git/ai-review.diff || fail "untracked file missing from diff"
grep -q ".git/ai-review.diff" <<<"$out" || fail "prompt doesn't point at the diff file"
grep -q "add a greeting file" .git/ai-review.log || fail "live log not written"
grep -q "round 1 notes" <<<"$out" || fail "notes not passed"
grep -q "add a greeting file" <<<"$out" || fail "task not passed"
"$script" agy >/dev/null 2>&1 && fail "missing task accepted"
grep -q "round 1/5" <<<"$out" || fail "default cap should be 5"

"$script" nope t >/dev/null 2>&1 && fail "unknown reviewer accepted"
AI_REVIEW_MAX_ROUNDS=abc "$script" agy t >/dev/null 2>&1 && fail "non-numeric cap accepted"

# Cap: rounds 2 and 3 run, round 4 is refused, then the counter starts over.
export AI_REVIEW_MAX_ROUNDS=3
"$script" agy t >/dev/null; "$script" agy t >/dev/null
grep -q "^STOP" <<<"$("$script" agy t)" || fail "cap not enforced"
grep -q "round 1/3" <<<"$("$script" agy t)" || fail "counter not reset after cap"

# LGTM resets the counter.
STUB_OUT="LGTM" "$script" agy t >/dev/null
grep -q "round 1/3" <<<"$("$script" agy t)" || fail "counter not reset after LGTM"

grep -q "returned no review" <<<"$(STUB_OUT="" "$script" agy t)" || fail "empty review not reported"

# pi reviewer: final text returned, tools read-only, model passed through.
unset AI_REVIEW_MAX_ROUNDS
out=$(AI_REVIEW_MODEL=sonnet:high "$script" pi "pi task")
grep -q "pi task" <<<"$out" || fail "pi review not returned"
grep -q -- "--tools read,grep,find,ls" "$STUB_ARGS" || fail "pi reviewer not read-only"
grep -q -- "--model sonnet:high" "$STUB_ARGS" || fail "model not passed to pi"
grep -q "→ read" .git/ai-review.log || fail "pi tool calls not logged"
"$script" pi t >/dev/null; grep -q -- "--model" "$STUB_ARGS" && fail "--model passed without AI_REVIEW_MODEL"
STUB_OUT="LGTM" "$script" pi t >/dev/null

echo "OK"
