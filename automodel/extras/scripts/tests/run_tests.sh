#!/usr/bin/env bash
# Deterministic tests of launch_workers.sh, worker_status.sh and usage_report.py (no model calls, no real jobs).
#   bash <skill>/extras/scripts/tests/run_tests.sh
set -u
HERE=$(cd "$(dirname "$0")" && pwd); S=$HERE/..; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin"; cp "$HERE/fake_codex" "$T/bin/codex"; cp "$HERE/fake_claude" "$T/bin/claude"; chmod +x "$T/bin/codex" "$T/bin/claude"
export PATH="$T/bin:$PATH"
unset CODEX_HOME CLAUDE_CONFIG_DIR; for v in $(compgen -v AM_); do unset "$v"; done   # no settings from the caller
export AM_RETRY_WAIT=0 AM_MAX_TRIES=2 AM_STAGGER=0
pass=0; failn=0
check() { if eval "$2"; then pass=$((pass+1)); echo "ok   $1"; else failn=$((failn+1)); echo "FAIL $1"; fi; }
setup() {  # fresh project with meta_1, two agents, validator requiring result.json status ok
  rm -rf "$T/p"; mkdir -p "$T/p/meta_1/agent_1" "$T/p/meta_1/agent_2"; cd "$T/p"
  printf '1 codex m low 2\n2 codex m low 2' > meta_1/agents.conf; echo spec > meta_1/COMMON_PROMPT.md
  echo dir | tee meta_1/agent_1/DIRECTION.md > meta_1/agent_2/DIRECTION.md
  printf '#!/bin/sh\ngrep -q "\\"status\\":\\"ok\\"" "$1/result.json" 2>/dev/null\n' > meta_1/done_attempt.sh; chmod +x meta_1/done_attempt.sh
}
run() { bash "$S/launch_workers.sh" meta_1 "$@" > meta_1/launch.log 2>&1; echo $?; }

setup; rm meta_1/done_attempt.sh; check "refuses to start without a completion validator" '[ "$(run)" = 1 ]'
setup; rc=$(run); check "normal run: exit 0, all attempts and summaries" '[ "$rc" = 0 ] && [ -s meta_1/agent_2/summary.md ] && [ -f meta_1/agent_1/attempt_2/result.json ]'
check "manifest records start/end of every session" '[ "$(grep -c "\"event\":\"end\"" meta_1/launch_manifest.jsonl)" = 6 ]'
check "status counts validated attempts" 'bash "$S/worker_status.sh" meta_1 | grep -q "agent 1: 2/2 validated"'
printf 'first\nharness refuses gate G2 rows\n' > meta_1/agent_2/BLOCKER.md
check "status shows an agent's latest blocker" 'bash "$S/worker_status.sh" meta_1 | grep -q "BLOCKER: harness refuses gate G2 rows"'
setup
mkdir -p meta_1/agent_1/attempt_1 meta_1/agent_1/attempt_1b
for a in attempt_1 attempt_1b; do echo '{"status":"ok"}' > "meta_1/agent_1/$a/result.json"; done
check "status counts numbered attempts, not their variants" 'bash "$S/worker_status.sh" meta_1 | grep -q "agent 1: 1/2 validated"'
setup
for i in 1 2; do mkdir -p "meta_1/agent_1/attempt_$i"; echo '{"status":"ok"}' > "meta_1/agent_1/attempt_$i/result.json"; done
echo stale > meta_1/agent_1/summary.md
rc=$(run 1)
check "stale summary triggers a final summary session" '[ "$rc" = 0 ] && [ -f meta_1/agent_1/.summary.done ] && [ "$(grep -c "session exit" meta_1/agent_1/sessions.log)" = 1 ] && grep -q stale meta_1/agent_1/summary.previous.*'
setup
for i in 1 2; do mkdir -p "meta_1/agent_1/attempt_$i"; echo '{"status":"ok"}' > "meta_1/agent_1/attempt_$i/result.json"; done
echo stale > meta_1/agent_1/summary.md
rc=$(FAKE_MODE=empty run 1)
check "stale summary cannot satisfy an empty final-summary session" '[ "$rc" = 1 ] && [ ! -f meta_1/agent_1/.summary.done ]'
setup; rc=$(FAKE_MODE=empty run); check "empty outputs are not success (exit 1)" '[ "$rc" = 1 ] && grep -q FAILED meta_1/failed.log'
setup; rc=$(FAKE_MODE=badmodel run); check "configuration error fails at once" '[ "$rc" = 1 ] && [ "$(grep -c "session exit" meta_1/agent_1/sessions.log)" = 1 ]'
setup; rc=$(FAKE_MODE=flaky FAKE_COUNTER=$T/cnt run 1); check "transient failure is retried" '[ "$rc" = 0 ]'; rm -f "$T/cnt"
setup; printf '#!/bin/sh\nexit 17\n' > meta_1/after_agent.sh; chmod +x meta_1/after_agent.sh; rc=$(run)
check "failing after_agent hook fails the run" '[ "$rc" = 1 ] && grep -q "after_agent.sh exit 17" meta_1/failed.log'
setup; touch meta_1/STOP; rc=$(run); check "STOP: nothing starts, exit 3" '[ "$rc" = 3 ] && [ ! -d meta_1/agent_1/attempt_1 ]'
setup; FAKE_MODE=hang bash "$S/launch_workers.sh" meta_1 > meta_1/launch.log 2>&1 & L=$!; sleep 2
check "second launcher refused while one runs" '[ "$(run)" = 1 ]'
kill -TERM $L; wait $L 2>/dev/null; sleep 1
check "launcher TERM stops its workers and releases the lock" '! pgrep -x sleep -a 2>/dev/null | grep -qx "[0-9]* sleep 3187" && [ ! -d meta_1/.lock ]'
setup; export HB=$T/hb; FAKE_MODE=stubborn bash "$S/launch_workers.sh" meta_1 1 > meta_1/launch.log 2>&1 & L=$!; sleep 2
kill -TERM $L; wait $L 2>/dev/null; sleep 1; h1=$(cat "$HB"); sleep 1; h2=$(cat "$HB")
check "TERM-ignoring descendant is stopped (heartbeat ends)" '[ "$h1" = "$h2" ] && [ ! -d meta_1/.lock ]'
setup; ( FAKE_MODE=hang bash "$S/launch_workers.sh" meta_1 > meta_1/l1.log 2>&1 & FAKE_MODE=hang bash "$S/launch_workers.sh" meta_1 > meta_1/l2.log 2>&1 & wait ) & B=$!
sleep 3; n=$(grep -c "a1 start" meta_1/launch_manifest.jsonl 2>/dev/null || echo 0); nl=$(grep -l "already running" meta_1/l1.log meta_1/l2.log | wc -l)
check "simultaneous launchers: exactly one runs" '[ "$nl" = 1 ] && [ "$(grep -c "\"agent\":1,\"label\":\"a1\",.*start" meta_1/launch_manifest.jsonl)" = 1 ]'
kill -TERM $(cat meta_1/.lock/launcher) 2>/dev/null; wait $B 2>/dev/null
setup; mkdir -p meta_1/.lock; echo 999999 > meta_1/.lock/launcher; : > meta_1/.lock/groups
check "stale lock blocks launch until --reclaim" '[ "$(run)" = 1 ] && bash "$S/launch_workers.sh" --reclaim meta_1 >/dev/null && [ "$(run)" = 0 ]'
setup; mkdir -p meta_1/.lock; echo $$ > meta_1/.lock/launcher; : > meta_1/.lock/groups; echo "$(hostname) boot-before" > meta_1/.lock/host
check "lock from before a reboot is stale even if its PID is now in use" '[ "$(run)" = 1 ] && grep -q "stale lock" meta_1/launch.log && bash "$S/worker_status.sh" meta_1 | grep -q "before a reboot" && bash "$S/launch_workers.sh" --reclaim meta_1 | grep -q "before a reboot" && [ "$(run)" = 0 ]'
setup; mkdir -p meta_1/.lock; echo 999999 > meta_1/.lock/launcher; : > meta_1/.lock/groups; echo "otherhost-x b" > meta_1/.lock/host
check "lock taken on another host is not reclaimed here" '[ "$(run)" = 1 ] && grep -q "taken on otherhost-x" meta_1/launch.log && ! bash "$S/launch_workers.sh" --reclaim meta_1 2>/dev/null && [ -d meta_1/.lock ] && bash "$S/worker_status.sh" meta_1 | grep -q "taken on otherhost-x"'
setup; run >/dev/null; printf '#!/bin/sh\ntouch "$1/HOOKRAN"\n' > meta_1/after_agent.sh; chmod +x meta_1/after_agent.sh; rm -f meta_1/agent_*/.after_agent.done; touch meta_1/STOP; rc=$(run)
check "STOP blocks a pending after_agent hook" '[ "$rc" = 3 ] && [ ! -f meta_1/agent_1/HOOKRAN ]'
setup; FAKE_MODE=badmodel run >/dev/null; rc=$(FAKE_MODE=flaky FAKE_COUNTER=$T/cnt run 1)
check "old config error in the log does not block a retry" '[ "$rc" = 0 ]'; rm -f "$T/cnt"
setup; t0=$(date +%s); bash "$S/worker_status.sh" meta_1 --wait 60 >/dev/null; dt=$(( $(date +%s) - t0 ))
check "status --wait returns at once when no launcher runs" '[ "$dt" -le 1 ]'
check "status --wait rejects a bad deadline" '! bash "$S/worker_status.sh" meta_1 --wait x >/dev/null 2>&1'
FAKE_MODE=hang bash "$S/launch_workers.sh" meta_1 > meta_1/launch.log 2>&1 & L=$!; sleep 1; echo old > meta_1/failed.log; touch -d '1 hour ago' meta_1/failed.log
t0=$(date +%s); timeout 30 bash "$S/worker_status.sh" meta_1 --wait 3 >/dev/null; w=$?; dt=$(( $(date +%s) - t0 ))
check "status --wait keeps its deadline and ignores an old failed.log" '[ "$w" = 0 ] && [ "$dt" -ge 3 ] && [ "$dt" -le 6 ] && kill -0 $L 2>/dev/null'
kill -TERM $L; wait $L 2>/dev/null
setup; rc=$(run); rc2=$(run); check "re-run after completion is a no-op success" '[ "$rc2" = 0 ] && [ "$(grep -c "session exit" meta_1/agent_1/sessions.log)" = 3 ]'

# usage_report fixtures (fake HOME)
export HOME=$T/home; P=$T/home/proj; mkdir -p "$P" "$P-sibling" "$HOME/.codex/sessions/2026/01/01"
cf=$HOME/.codex/sessions/2026/01/01/rollout-2026-01-01T09-00-00-x.jsonl
tc() { printf '{"timestamp":"%s","type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"n":%s},"last_token_usage":{"input_tokens":%s,"cached_input_tokens":%s,"output_tokens":5}}}}\n' "$@"; }
{ printf '{"timestamp":"2026-01-01T09:00:00Z","type":"session_meta","payload":{"id":"s1","cwd":"%s"}}\n' "$P"
  tc 2026-01-01T09:30:00Z 1 100 50; tc 2026-01-01T10:30:00Z 2 200 100; tc 2026-01-01T10:30:01Z 2 200 100; tc 2026-01-01T12:30:00Z 3 400 0; } > "$cf"
sed "s#$P\"#$P-sibling\"#; s/s1/s2/" "$cf" > "${cf%x.jsonl}y.jsonl"
cd "$P"; out=$(python3 "$S/usage_report.py" codex --cwd . --since 2026-01-01T10:00 --until 2026-01-01T12:00)
check "usage: relative cwd, event window, sibling excluded, duplicate total skipped" 'echo "$out" | tail -1 | grep -q "\"calls\": 1, \"input\": 200"'
out=$(python3 "$S/usage_report.py" codex --session "$cf"); check "usage: --session for codex" 'echo "$out" | tail -1 | grep -q "\"calls\": 3"'
# Claude Code session fixture: window filter, cwd, worker tagging, sub-agent
CP=$HOME/.claude/projects/$(echo "$P" | sed 's/[^A-Za-z0-9]/-/g'); mkdir -p "$CP/sess1/subagents"
ev() { printf '{"type":"assistant","timestamp":"%s","cwd":"%s","message":{"id":"%s","model":"m","usage":{"input_tokens":1,"cache_read_input_tokens":%s,"cache_creation_input_tokens":0,"output_tokens":2},"content":[]}}\n' "$@"; }
{ printf '{"type":"user","cwd":"%s","message":{"content":"You are agent 2 of meta-iteration meta_1 of an automodel search"}}\n' "$P"
  ev 2026-01-01T09:00:00Z "$P" a 9; ev 2026-01-01T10:30:00Z "$P" b 99; ev 2026-01-01T10:30:00Z "$P" b 99; } > "$CP/sess1.jsonl"
ev 2026-01-01T10:45:00Z "$P" c 49 > "$CP/sess1/subagents/agent-x.jsonl"
cd "$P"; out=$(python3 "$S/usage_report.py" claude --since 2026-01-01T10:00 --until 2026-01-01T12:00)
check "usage (claude): worker tag" 'echo "$out" | grep -q "\"role\": \"worker\".*\"agent\": 2"'
check "usage (claude): window, duplicate message counted once, sub-agent" 'echo "$out" | tail -1 | grep -q "\"calls\": 2, \"input\": 150"'
check "usage: malformed or reversed bounds are errors" '! python3 "$S/usage_report.py" claude --since 2026-13-45 >/dev/null 2>&1 && ! python3 "$S/usage_report.py" claude --since 2026-01-02 --until 2026-01-01 >/dev/null 2>&1'
cp -r "$HOME/.claude" "$T/alt_claude"; cp -r "$HOME/.codex" "$T/alt_codex"; mkdir -p "$T/empty"
cd "$P"; out=$(HOME=$T/empty CLAUDE_CONFIG_DIR=$T/alt_claude python3 "$S/usage_report.py" claude --since 2026-01-01T10:00 --until 2026-01-01T12:00)
out2=$(HOME=$T/empty python3 "$S/usage_report.py" codex --home "$T/alt_codex" --cwd . --since 2026-01-01T10:00 --until 2026-01-01T12:00)
check "usage: separate homes from the environment or --home" 'echo "$out" | tail -1 | grep -q "\"calls\": 2, \"input\": 150" && echo "$out2" | tail -1 | grep -q "\"calls\": 1, \"input\": 200"'
mf=$HOME/.codex/sessions/2026/01/01/rollout-2026-01-01T09-00-00-m.jsonl
{ printf '{"timestamp":"2026-01-01T09:00:00Z","type":"session_meta","payload":{"id":"s3","cwd":"%s"}}\n' "$P"
  printf '{"timestamp":"2026-01-01T10:00:00Z","type":"turn_context","payload":{"model":"A","effort":"low"}}\n'; tc 2026-01-01T10:30:00Z 5 10 0
  printf '{"timestamp":"2026-01-01T13:00:00Z","type":"turn_context","payload":{"model":"B","effort":"high"}}\n'; tc 2026-01-01T13:30:00Z 6 10 0; } > "$mf"
out=$(python3 "$S/usage_report.py" codex --session "$mf" --since 2026-01-01T10:00 --until 2026-01-01T12:00)
check "usage: model label from counted calls only" 'echo "$out" | head -1 | grep -q "\"model\": \"A\", \"effort\": \"low\""'
# Recover sessions logged under a path alias when queried by the physical project path.
alias_dir="$T/alias"
mkdir -p "$T/physical"
ln -s "$T/physical" "$alias_dir"
ad="$HOME/.claude/projects/$(echo "$alias_dir" | sed 's/[^A-Za-z0-9]/-/g')"
mkdir -p "$ad"
printf '{"type":"user","cwd":"%s","message":{"content":"test"}}\n' "$alias_dir" > "$ad/alias.jsonl"
ev 2026-01-01T10:30:00Z "$alias_dir" alias1 9 | sed 's/"type":"assistant"/"type":"assistant","perTurnEffort":"high"/' >> "$ad/alias.jsonl"
out=$(python3 "$S/usage_report.py" claude --cwd "$T/physical" --since 2026-01-01)
check "usage finds a path alias and recovers the effort of the counted response" 'echo "$out" | head -1 | grep -q "\"effort\": \"high\", \"calls\": 1"'

# claude workers: usage-limit waits, phase sessions with a job_state hook, isolation flags
csetup() { setup; printf '1 claude m - 1' > meta_1/agents.conf; export AM_CLAUDE_FLAGS="--x"; rm -f "$T/cnt" "$T/args" "$T/prompts"; }
csetup; rc=$(FAKE_MODE=limit FAKE_LIMITS=4 FAKE_COUNTER=$T/cnt AM_LIMIT_WAIT=0 AM_MAX_TRIES=1 run 1)
check "usage limit: waits without spending retries, then finishes" '[ "$rc" = 0 ] && [ "$(grep -c "usage/rate limit" meta_1/agent_1/sessions.log)" = 4 ]'
csetup; rc=$(FAKE_MODE=limit FAKE_LIMITS=4 FAKE_COUNTER=$T/cnt AM_LIMIT_WAIT=0 AM_LIMIT_MAX_H=0 AM_MAX_TRIES=1 run 1)
check "usage limit: zero waiting budget falls back to the retry cap" '[ "$rc" = 1 ]'
# several accounts (AM_CLAUDE_TOKENS): preference order, failover on a limit, return to the first, no token in logs
tsetup() { csetup; mkdir -p "$T/tok"; echo tokA > "$T/tok/a"; echo tokB > "$T/tok/b"; chmod 600 "$T/tok/a" "$T/tok/b"; rm -f "$T/toks"
  export AM_CLAUDE_TOKENS="$T/tok/a:$T/tok/b"; }
tsetup; rc=$(FAKE_MODE=tokenlimit FAKE_BAD=tokZ FAKE_TOKENS=$T/toks run 1)
check "tokens: the first listed token is used while it has usage" '[ "$rc" = 0 ] && ! grep -qv tokA "$T/toks"'
tsetup; t0=$(date +%s); rc=$(FAKE_MODE=tokenlimit FAKE_BAD=tokA FAKE_COUNTER=$T/cnt FAKE_TOKENS=$T/toks AM_LIMIT_WAIT=600 AM_MAX_TRIES=1 run 1); dt=$(( $(date +%s) - t0 ))
check "tokens: a limit on the first moves on at once to the next (no wait, no retry spent)" '[ "$rc" = 0 ] && [ "$dt" -lt 30 ] && [ "$(head -2 "$T/toks" | tr "\n" " ")" = "tokA tokB " ] && grep -q "continuing with token 2" meta_1/agent_1/sessions.log'
check "tokens: the mark is shared, so later sessions skip the limited token" '[ "$(tail -n +2 "$T/toks" | grep -c tokA)" = 0 ]'
check "tokens: no token text in logs or manifest" '! grep -rq "tokA\|tokB" meta_1/agent_1/sessions.log meta_1/launch_manifest.jsonl meta_1/launch.log'
tsetup; rc=$(FAKE_MODE=tokenlimit FAKE_BAD=tokA FAKE_LIMITS=1 FAKE_COUNTER=$T/cnt FAKE_TOKENS=$T/toks FAKE_SLEEP=2 AM_LIMIT_WAIT=1 AM_MAX_TRIES=1 run 1)
check "tokens: an expired mark returns sessions to the first token" '[ "$rc" = 0 ] && [ "$(tr "\n" " " < "$T/toks")" = "tokA tokB tokA " ]'
tsetup; rc=$(FAKE_MODE=tokenlimit FAKE_BAD="tokA tokB" FAKE_LIMITS=3 FAKE_COUNTER=$T/cnt FAKE_TOKENS=$T/toks AM_LIMIT_WAIT=1 AM_MAX_TRIES=1 run 1)
check "tokens: with every token limited the agent waits, then finishes" '[ "$rc" = 0 ] && grep -q "every token marked limited" meta_1/agent_1/sessions.log'
tsetup; rm "$T/tok/a"; rc=$(FAKE_MODE=tokenlimit FAKE_BAD=tokZ FAKE_TOKENS=$T/toks run 1)
check "tokens: a missing token file is skipped" '[ "$rc" = 0 ] && ! grep -qv tokB "$T/toks"'
unset AM_CLAUDE_TOKENS
csetup; printf '#!/bin/sh\nf="$1/.running"; [ -f "$f" ] || exit 2\nn=$(cat "$f"); if [ "$n" -gt 0 ]; then echo $((n-1)) > "$f"; exit 0; fi; rm -f "$f"; exit 1\n' > meta_1/job_state.sh; chmod +x meta_1/job_state.sh
rc=$(FAKE_MODE=phased FAKE_PROMPTS=$T/prompts AM_JOB_POLL=0 AM_MAX_TRIES=1 run 1)
check "phase sessions: end at a job, resume when it finishes, no retry spent" '[ "$rc" = 0 ] && [ -f meta_1/agent_1/attempt_1/result.json ] && grep -q "resumes after jobs" meta_1/agent_1/sessions.log'
check "phase sessions: the resume session gets the resume prompt and the hand-off rule" 'grep -q "Resume attempt 1" "$T/prompts" && grep -q "end the session" "$T/prompts"'
csetup; printf '#!/bin/sh\ntouch meta_1/STOP; exit 0\n' > meta_1/job_state.sh; chmod +x meta_1/job_state.sh
rc=$(FAKE_MODE=phased FAKE_PROMPTS=$T/prompts AM_JOB_POLL=0 AM_MAX_TRIES=1 run 1)
check "STOP while a job is pending: exit 3, no resume session, state and receipt kept" '[ "$rc" = 3 ] && ! grep -q "Resume attempt" "$T/prompts" && [ -f meta_1/agent_1/attempt_1/STATE.md ] && [ -f meta_1/agent_1/attempt_1/.running ] && grep -rq "STOP while jobs run" meta_1'
csetup; printf '#!/bin/sh\nexit 1\n' > meta_1/job_state.sh; chmod +x meta_1/job_state.sh
rc=$(FAKE_MODE=stuck AM_JOB_POLL=0 AM_RETRY_WAIT=0 AM_MAX_TRIES=2 run 1)
check "phase sessions: repeatedly uncollected results spend retries, not free phases" '[ "$rc" = 1 ] && [ "$(grep -c "session exit" meta_1/agent_1/sessions.log)" = 3 ]'
csetup; rc=$(FAKE_MODE=phased FAKE_PROMPTS=$T/prompts AM_MAX_TRIES=1 run 1)
check "voluntary hand-off (fresh STATE.md, no job pending) resumes without spending a retry" '[ "$rc" = 0 ] && grep -q "handed over to a fresh session" meta_1/agent_1/sessions.log && grep -q "Resume attempt 1" "$T/prompts"'
csetup; rc=$(FAKE_PROMPTS=$T/prompts AM_SESSION_CALLS=37 run 1)
check "session length from AM_SESSION_CALLS reaches the worker prompt" '[ "$rc" = 0 ] && grep -q "about 37 model calls" "$T/prompts"'
csetup; AM_CLAUDE_FLAGS="--allowedTools 'Bash(python3 harness/submit.py:*)' Read" rc=$(FAKE_ARGS=$T/args run 1)
check "permission flags keep quoted rules with spaces as one argument" '[ "$rc" = 0 ] && grep -qxF "Bash(python3 harness/submit.py:*)" "$T/args" && grep -qx "Read" "$T/args"'
csetup; AM_CLAUDE_FLAGS="--allowedTools 'Bash(x" rc=$(run 1); check "unbalanced quotes in permission flags are refused" '[ "$rc" = 1 ] && grep -q "unbalanced quotes" meta_1/launch.log'
csetup; AM_CLAUDE_FLAGS="--allowedTools 'Edit({agent_dir}/**)'" rc=$(FAKE_ARGS=$T/args run 1)
check "{agent_dir} in permission flags becomes the worker's own folder" '[ "$rc" = 0 ] && grep -qxF "Edit(meta_1/agent_1/**)" "$T/args"'
csetup; rc=$(FAKE_ARGS=$T/args run 1); cp "$T/args" "$T/args.iso"
check "isolation: claude workers exclude outside instruction files, memory, skills and MCP" '[ "$rc" = 0 ] && grep -q -- "--disable-slash-commands" "$T/args" && grep -q "claudeMdExcludes" "$T/args" && grep -q "autoMemoryEnabled" "$T/args"'
csetup; rc=$(FAKE_ARGS=$T/args AM_ISOLATE=0 run 1)
check "isolation can be switched off" '[ "$rc" = 0 ] && ! grep -q "claudeMdExcludes" "$T/args"'
check "isolation: the project's own instruction files are excluded at any depth by default" 'grep -q "$T/p/\*\*/CLAUDE.md" "$T/args.iso"'
csetup; rc=$(FAKE_ARGS=$T/args AM_WORKER_PROJECT_MD=1 run 1)
check "isolation: AM_WORKER_PROJECT_MD=1 keeps them" '[ "$rc" = 0 ] && grep -q claudeMdExcludes "$T/args" && ! grep -q "$T/p/\*\*/CLAUDE.md" "$T/args"'
csetup; echo rule > meta_1/WORKER_RULES.md; rc=$(FAKE_ARGS=$T/args AM_ISOLATE=0 run 1)
check "worker rules reach claude workers also without isolation" '[ "$rc" = 0 ] && grep -q -- "--append-system-prompt-file" "$T/args"'
setup; printf '1 codex m low 1' > meta_1/agents.conf; printf 'say "hi"\n\tuse C:\\x\n' > meta_1/WORKER_RULES.md
rc=$(FAKE_ARGS=$T/args run 1)
check "isolation (codex): no user config or memories, project root = launch dir, no project instruction files" '[ "$rc" = 0 ] && grep -qx -- "--ignore-user-config" "$T/args" && grep -qx "memories" "$T/args" && grep -qx "project_root_markers=\[\]" "$T/args" && grep -qx "project_doc_max_bytes=0" "$T/args"'
check "worker rules reach codex workers as an escaped TOML string" 'grep -qxF "developer_instructions=\"say \\\"hi\\\"\\n\\tuse C:\\\\x\"" "$T/args"'
setup; printf '1 codex m low 1' > meta_1/agents.conf; rc=$(FAKE_ARGS=$T/args AM_ISOLATE=0 run 1)
check "isolation (codex) can be switched off" '[ "$rc" = 0 ] && ! grep -q -- "--ignore-user-config" "$T/args"'
setup; printf '1 codex m low 1' > meta_1/agents.conf; rc=$(FAKE_MODE=hang AM_SESSION_MAX=2 AM_MAX_TRIES=1 run 1)
check "AM_SESSION_MAX stops an overlong session, ends its processes and fails the try" '[ "$rc" = 1 ] && grep -q "session limit" meta_1/agent_1/sessions.log && ! pgrep -x sleep -a 2>/dev/null | grep -qx "[0-9]* sleep 3187"'
setup; printf '1 codex m low 1' > meta_1/agents.conf; export HB=$T/hb2; rc=$(FAKE_MODE=stubborn AM_SESSION_MAX=2 AM_MAX_TRIES=1 run 1)
sleep 1; h1=$(cat "$HB"); sleep 1; h2=$(cat "$HB")
check "the session limit also ends TERM-ignoring descendants" '[ "$rc" = 1 ] && [ "$h1" = "$h2" ] && [ ! -d meta_1/.lock ]'
csetup; rc=$(FAKE_MODE=hang AM_SESSION_MAX=2 AM_MAX_TRIES=1 run 1)
check "the session limit applies to claude workers too" '[ "$rc" = 1 ] && grep -q "session limit" meta_1/agent_1/sessions.log && ! pgrep -x sleep -a 2>/dev/null | grep -qx "[0-9]* sleep 3188"'
csetup; printf '#!/bin/sh\nexit 1\n' > meta_1/job_state.sh; chmod +x meta_1/job_state.sh
rc=$(FAKE_MODE=hang AM_SESSION_MAX=1 AM_MAX_TRIES=1 run 1)
check "a timed-out session spends its try even with finished work to collect" '[ "$rc" = 1 ] && [ "$(grep -c "session exit" meta_1/agent_1/sessions.log)" = 1 ]'
setup; mkdir -p meta_1/agent_1/attempt_1; echo pending > meta_1/agent_1/attempt_1/STATE.md
touch -d '1 minute hence' meta_1/agent_1/attempt_1/STATE.md
rc=$(FAKE_MODE=empty AM_MAX_PHASES=2 AM_MAX_TRIES=1 run 1)
check "unchanged handoff cannot buy extra worker sessions" '[ "$rc" = 1 ] && [ "$(grep -c "session exit" meta_1/agent_1/sessions.log)" = 1 ]'
setup; rc=$(AM_SESSION_MAX=x run 1); check "a non-numeric AM_SESSION_MAX is refused" '[ "$rc" = 1 ] && grep -q "whole number of seconds" meta_1/launch.log'
unset AM_CLAUDE_FLAGS
cd /; echo "passed $pass, failed $failn"; [ "$failn" -eq 0 ]
