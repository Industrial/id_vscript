#!/usr/bin/env bash
# The first scripts of an earlier bench/run.sh, compiled again by another
# vscript: what a change to the prelude or the forgiving pass does to the
# same scripts, with no live session (deterministic, free).
#
#   bench/recheck.sh LABEL [REPO]     prints id, ok|fail and the first error
#
#   VSCRIPT   the vscript binary (default: vscript on PATH)
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
label=${1:?usage: bench/recheck.sh LABEL [REPO]}
repo=$(cd "${2:-.}" && pwd)
vscript=$(command -v "${VSCRIPT:-vscript}")
"$vscript" warm >/dev/null
ok=0
total=0
for script in "$here/results/$label"/*.vlt; do
    id=$(basename "$script" .vlt)
    out=$(cd "$repo" && "$vscript" run "$script" 2>&1 || true)
    total=$((total + 1))
    if grep -q '^vscript: the script does not compile' <<<"$out"; then
        printf '%s\tfail\t%s\n' "$id" "$(sed -n 2p <<<"$out")"
    else
        ok=$((ok + 1))
        printf '%s\tok\n' "$id"
    fi
done
echo "recheck $label: $ok/$total compile"
