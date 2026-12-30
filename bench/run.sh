#!/usr/bin/env bash
# The first-try compile benchmark: each task in tasks.tsv goes to a fresh
# `claude -p` session whose only context is vscript's MCP server (its
# instructions and the `run` tool's description) and a two-line system
# prompt. No built-in tools, no settings, hooks, CLAUDE.md or memory. The
# first script the session sends to `run` is kept, with vscript's answer; a
# task counts as a first-try compile when that answer is not "the script does
# not compile". Live sessions cost tokens, so this runs on demand, never in CI.
#
#   bench/run.sh LABEL [REPO]   sessions over REPO (default: the current directory)
#
#   VSCRIPT       the vscript binary to serve (default: vscript on PATH)
#   BENCH_MODEL   the model (default: Claude Code's default)
#   BENCH_JOBS    sessions at once (default 2, at most 2)
#   BENCH_ONLY    a regex of task ids to run (default: all)
#
# Results: bench/results/LABEL/<id>.{jsonl,vlt,out} and bench/results/LABEL.tsv
# (id, first-try ok|fail|none, cost in USD).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
label=${1:?usage: bench/run.sh LABEL [REPO]}
repo=$(cd "${2:-.}" && pwd)
vscript=$(command -v "${VSCRIPT:-vscript}")
jobs=${BENCH_JOBS:-2}
[ "$jobs" -gt 2 ] && jobs=2
out="$here/results/$label"
mkdir -p "$out"

avail=$(free -g | awk '/^Mem:/{print $7}')
if [ "$avail" -lt 16 ]; then
    echo "bench: only ${avail}G available, need 16" >&2
    exit 75
fi

cfg="$out/mcp.json"
jq -n --arg cmd "$vscript" --arg cache "${VSCRIPT_CACHE:-}" \
    '{mcpServers: {vscript: {command: $cmd, args: ["mcp"], env: (if $cache == "" then {} else {VSCRIPT_CACHE: $cache} end)}}}' >"$cfg"
"$vscript" warm >/dev/null

system="You are a coding agent working in the git repository in the current directory (it is on GitHub). Answer the user's question in a few lines. Your only tool is vscript's run: compute the answer with one script."

one() {
    id=$1
    task=$2
    log="$out/$id.jsonl"
    model=()
    [ -n "${BENCH_MODEL:-}" ] && model=(--model "$BENCH_MODEL")
    (cd "$repo" && timeout 300 claude -p "$task" "${model[@]}" \
        --setting-sources "" --strict-mcp-config --mcp-config "$cfg" \
        --tools "" --allowedTools mcp__vscript__run --system-prompt "$system" \
        --no-session-persistence --output-format stream-json --verbose \
        --max-turns 2) >"$log" 2>"$out/$id.err" || true
    call=$(jq -c 'select(.type == "assistant") | .message.content[]? | select(.type == "tool_use" and .name == "mcp__vscript__run")' "$log" | head -1)
    cost=$(jq -r 'select(.type == "result") | .total_cost_usd // 0' "$log" | tail -1)
    if [ -z "$call" ]; then
        printf '%s\tnone\t%s\n' "$id" "${cost:-0}" >"$out/$id.row"
        return
    fi
    use=$(jq -r '.id' <<<"$call")
    jq -r '.input.script' <<<"$call" >"$out/$id.vlt"
    jq -r --arg use "$use" 'select(.type == "user") | .message.content[]? | select(.type == "tool_result" and .tool_use_id == $use) | .content | if type == "string" then . else (map(.text // "") | join("\n")) end' "$log" >"$out/$id.out"
    verdict=ok
    grep -q '^vscript: the script does not compile' "$out/$id.out" && verdict=fail
    printf '%s\t%s\t%s\n' "$id" "$verdict" "${cost:-0}" >"$out/$id.row"
}
export -f one
export out repo cfg system BENCH_MODEL

grep -E "^(${BENCH_ONLY:-.*})	" "$here/tasks.tsv" | while IFS=$'\t' read -r id task; do
    printf '%s\0%s\0' "$id" "$task"
done | xargs -0 -n 2 -P "$jobs" bash -c 'one "$0" "$1"'

cat "$out"/*.row | sort >"$out.tsv"
total=$(wc -l <"$out.tsv")
ok=$(grep -c $'\tok\t' "$out.tsv" || true)
cost=$(awk -F'\t' '{s += $3} END {printf "%.2f", s}' "$out.tsv")
echo "bench $label: $ok/$total compiled on the first try; \$$cost"
