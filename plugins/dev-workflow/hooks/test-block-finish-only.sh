#!/usr/bin/env bash
# Tests block-finish-only.sh in a scratch repo, with the ways agents have run a Finish-only script and have read one.
# usage: bash hooks/test-block-finish-only.sh
set -uo pipefail
hook="$(cd "$(dirname "$0")" && pwd)/block-finish-only.sh"
repo=$(mktemp -d)
trap 'rm -rf "$repo"' EXIT
git init -q "$repo"
mkdir -p "$repo/.claude" "$repo/apple"
failed=0

expect() {   # <deny|allow> <agent_id> <command>
  local out got=allow
  out=$(jq -n --arg agent "$2" --arg command "$3" --arg cwd "$repo/apple" '{cwd: $cwd, tool_input: {command: $command}} + (if $agent == "" then {} else {agent_id: $agent} end)' | bash "$hook") || got=error
  if grep -q '"deny"' <<<"$out"; then got=deny; fi
  if [ "$got" = "$1" ]; then echo "ok   $1: $3"; else echo "FAIL expected $1, got $got: $3"; failed=1; fi
}

sub=a0124da9ffdab06b4
expect allow "$sub" 'Scripts/quick.sh'   # no list yet
printf '# Run once, at Finish.\napple/Scripts/quick.sh\n\napple/Scripts/ci.sh\n' >"$repo/.claude/finish-only.txt"

expect deny  "$sub" 'Scripts/quick.sh'
expect deny  "$sub" 'cd /repo/apple && Scripts/quick.sh > /tmp/quick.log 2>&1; tail -25 /tmp/quick.log'
expect deny  "$sub" 'cd /repo/apple && (Scripts/quick.sh > /tmp/s4.log 2>&1; echo done)'
expect deny  "$sub" 'Scripts/check-imports.sh | tail -3; /repo/apple/Scripts/ci.sh'
expect deny  "$sub" 'FOO=1 timeout -k 5 1800 bash -x ./Scripts/quick.sh'
expect deny  "$sub" '"$WT/apple/Scripts/quick.sh" 2>&1 | tail'
expect deny  "$sub" $'cd apple\nif ! Scripts/quick.sh; then echo red; fi'
expect allow "$sub" 'grep -n "xcodebuild" Scripts/quick.sh Scripts/gate-parts.sh | head'
expect allow "$sub" 'grep -nE "quick.sh|ci.sh" AGENTS.md'
expect allow "$sub" 'sed -n 95,118p Scripts/quick.sh'
expect allow "$sub" 'bash -n Scripts/quick.sh'
expect allow "$sub" 'pkill -f "Scripts/quick.sh"'
expect allow "$sub" 'Scripts/test-quick.sh; Scripts/quick.sh.bak'
expect allow "$sub" 'git commit -m "Finish; Scripts/quick.sh runs once"'
expect allow "$sub" $'cat > notes.md <<\'EOF\'\nScripts/quick.sh\nEOF'
expect allow "$sub" 'Scripts/test-package.sh --build --filter SearchTests'
expect allow ""     'Scripts/quick.sh'
[ "$failed" = 0 ] && echo "block-finish-only: all green" || { echo "block-finish-only: FAILED"; exit 1; }
