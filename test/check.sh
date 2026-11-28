#!/bin/bash
# Runs ai-review against a throwaway repo with stub reviewer CLIs, so no quota is used.
set -euo pipefail
script="$(cd "$(dirname "$0")/.." && pwd)/bin/ai-review"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

mkdir "$tmp/stub" "$tmp/repo"
# Stub speaks agy's stream-json: streams and returns the prompt it was given, or $STUB_OUT if set.
# It starts with a non-JSON line, like an update notice, and exits 1 after its output if $STUB_FAIL is set.
cat > "$tmp/stub/agy" <<'EOF'
#!/bin/bash
r="${STUB_OUT-${@: -1}}"
echo "A new version of agy is available"
jq -cn --arg r "$r" '{event:"step_update",step_update:{step_type:"agent_response",state:"ACTIVE",text_delta:$r}},
                     {event:"result",result:{response:$r}}'
[ -z "${STUB_FAIL:-}" ]
EOF
cat > "$tmp/stub/claude" <<'EOF5'
#!/bin/bash
echo "$*" > "$STUB_ARGS"; echo "${@: -1}"
EOF5
# Stub speaks pi's --mode json and records its args, to check read-only tools and --model.
cat > "$tmp/stub/pi" <<'EOF2'
#!/bin/bash
echo "$*" > "$STUB_ARGS"
r="${STUB_OUT-${@: -1}}"
jq -cn --arg r "$r" '{type:"tool_execution_start",toolName:"read",args:{path:"x"}},
  {type:"message_update",assistantMessageEvent:{type:"text_delta",delta:$r}},
  {type:"message_end",message:{role:"assistant",content:[{type:"text",text:$r}]}}'
EOF2
# Stubs speak codex exec --json and opencode run --format json, ending with an earlier message
# that must not be taken as the review.
cat > "$tmp/stub/codex" <<'EOF3'
#!/bin/bash
echo "$*" > "$STUB_ARGS"
jq -cn --arg r "${@: -1}" '{type:"item.completed",item:{type:"agent_message",text:"Reading the diff."}},
  {type:"item.started",item:{type:"command_execution",command:"cat x"}},
  {type:"item.completed",item:{type:"agent_message",text:$r}}'
EOF3
cat > "$tmp/stub/opencode" <<'EOF4'
#!/bin/bash
echo "$*" > "$STUB_ARGS"
jq -cn --arg r "${@: -1}" '{type:"step_start"},{type:"text",part:{text:"Reading the diff."}},
  {type:"tool_use",part:{tool:"read",state:{input:{filePath:"x"}}}},
  {type:"step_start"},{type:"text",part:{text:$r}},{type:"step_finish"}'
EOF4
chmod +x "$tmp/stub/"*
export STUB_ARGS="$tmp/pi-args"
export PATH="$tmp/stub:$PATH"
# Ignore the user's installed defaults; the config case below writes its own.
export XDG_CONFIG_HOME="$tmp/cfg"
unset AI_REVIEWER AI_REVIEW_MODEL AI_REVIEW_MAX_ROUNDS
fail() { echo "FAIL: $1"; exit 1; }

cd "$tmp/repo"
c() { git -c user.email=t@t -c user.name=t commit -q "$@"; }
git init -q && c --allow-empty -m init

"$script" agy t >/dev/null && fail "review ran without ai-review start"
echo dirty > pre.txt
"$script" start >/dev/null && fail "start accepted a dirty tree"
rm pre.txt
"$script" start >/dev/null || fail "start on a clean tree"
out=$("$script" agy t)
grep -q "^No changes to review.$" <<<"$out" || fail "nothing committed"
[ "$(tail -1 <<<"$out")" = "[ai-review finished]" ] || fail "finished marker not last"

# Called from a subfolder, a committed file at the repo root must still be reviewed.
mkdir sub && echo hello > new_file.txt
out=$(cd sub && "$script" agy t) && fail "uncommitted work not refused"
grep -q "Uncommitted" <<<"$out" || fail "uncommitted message missing"
git add -A && c -m "Add greeting file"
out=$(cd sub && "$script" agy "add a greeting file" "round 1 notes")
grep -q "new_file.txt" .git/ai-review.diff || fail "committed file missing from diff"
grep -q ".git/ai-review.diff" <<<"$out" || fail "prompt doesn't point at the diff file"
grep -q "Add greeting file" <<<"$out" || fail "commit list not in prompt"
grep -q "ai-review.delta.diff" <<<"$out" && fail "round 1 should have no delta file"
grep -q "add a greeting file" .git/ai-review.log || fail "live log not written"
grep -q "round 1 notes" <<<"$out" || fail "notes not passed"
[ "$(tail -1 <<<"$out")" = "[ai-review finished]" ] || fail "finished marker missing after a review"
grep -q "round 1/5" <<<"$out" || fail "default cap should be 5"
"$script" agy >/dev/null 2>&1 && fail "missing task accepted"
"$script" nope t >/dev/null 2>&1 && fail "unknown reviewer accepted"
AI_REVIEW_MAX_ROUNDS=abc "$script" agy t >/dev/null 2>&1 && fail "non-numeric cap accepted"

grep -q "No new commits" <<<"$("$script" agy t)" || fail "re-review without new commits accepted"
echo fix >> new_file.txt && git add -A && c -m "Explain the greeting" -m "Reviewer asked why."
out=$("$script" agy t)
grep -q "round 2/5" <<<"$out" || fail "round 2 not counted"
grep -q "ai-review.delta.diff" <<<"$out" || fail "round 2 prompt lacks delta file"
grep -q "Explain the greeting" .git/ai-review.delta.diff && grep -q "Reviewer asked why" .git/ai-review.delta.diff || fail "delta lacks commit message"
grep -q "Add greeting file" .git/ai-review.delta.diff && fail "delta includes already-reviewed commit"
! git log --format=%s | grep -qi round || fail "round numbers leaked into history"

# Cap: round 3 runs, round 4 is refused and stays refused until the next start.
export AI_REVIEW_MAX_ROUNDS=3
c --allow-empty -m "Tidy" && "$script" agy t >/dev/null
c --allow-empty -m "Tidy more"
grep -q "^STOP" <<<"$("$script" agy t)" || fail "cap not enforced"
grep -q "^STOP" <<<"$("$script" agy t)" || fail "cap reset without start"
"$script" start >/dev/null; c --allow-empty -m "Next task"
grep -q "round 1/3" <<<"$("$script" agy t)" || fail "start didn't reset the loop"

c --allow-empty -m "Empty reply case"
grep -q "returned no review" <<<"$(STUB_OUT="" "$script" agy t)" || fail "empty review not reported"
grep -q "returned no review" <<<"$(STUB_FAIL=1 "$script" agy t)" || fail "failed reviewer passed off as a review"
grep -q "round 2/3" <<<"$("$script" agy t)" || fail "failed round blocked the retry or used up a round"
# An amended commit leaves the last reviewed one off the branch: the delta falls back to the whole task.
c --amend --allow-empty -m "Empty reply case, reworded"
grep -q "round 3/3" <<<"$("$script" agy t)" || fail "amended commit broke the review"
grep -q "Next task" .git/ai-review.delta.diff || fail "delta after amend lacks the task's commits"

# pi reviewer: final text returned, tools read-only, model passed through.
unset AI_REVIEW_MAX_ROUNDS
"$script" start >/dev/null; c --allow-empty -m "pi case"
out=$(AI_REVIEW_MODEL=sonnet:high "$script" pi "pi task")
grep -q "pi task" <<<"$out" || fail "pi review not returned"
grep -q -- "--tools read,grep,find,ls" "$STUB_ARGS" || fail "pi reviewer not read-only"
grep -q -- "--model sonnet:high" "$STUB_ARGS" || fail "model not passed to pi"
grep -q "→ read" .git/ai-review.log || fail "pi tool calls not logged"
c --allow-empty -m "pi case 2"
"$script" pi t >/dev/null; grep -q -- "--model" "$STUB_ARGS" && fail "--model passed without AI_REVIEW_MODEL"

# codex and opencode reviewers: only the final message returned, read-only, tool calls logged.
for r in codex opencode; do
  c --allow-empty -m "$r case"
  out=$(AI_REVIEW_MODEL=m1 "$script" $r "$r task")
  grep -q "$r task" <<<"$out" || fail "$r review not returned"
  grep -q "Reading the diff" <<<"$out" && fail "$r returned an earlier message"
  grep -q -- "--model m1" "$STUB_ARGS" || fail "model not passed to $r"
  grep -qE -- "--sandbox read-only|--agent plan" "$STUB_ARGS" || fail "$r reviewer not read-only"
  grep -q "→ " .git/ai-review.log || fail "$r tool calls not logged"
done

# `default` reads the installed config; the environment still wins over it.
mkdir -p "$tmp/cfg/review-loop"
printf 'AI_REVIEWER=${AI_REVIEWER:-pi}\nAI_REVIEW_MAX_ROUNDS=${AI_REVIEW_MAX_ROUNDS:-9}\n' > "$tmp/cfg/review-loop/config"
"$script" start >/dev/null; c --allow-empty -m "config case"
out=$("$script" default t)
grep -q "round 1/9" <<<"$out" || fail "config rounds not used"
grep -q "· pi ·" .git/ai-review.log || fail "config reviewer not used"
c --allow-empty -m "config case 2"
AI_REVIEWER=codex "$script" default t >/dev/null
grep -q "· codex ·" .git/ai-review.log || fail "env didn't override config"

c --allow-empty -m "claude case"
grep -q "claude case" <<<"$("$script" claude t)" || fail "claude review not returned"
grep -q -- "--tools Read,Grep,Glob" "$STUB_ARGS" || fail "claude reviewer not read-only"

echo "OK"
