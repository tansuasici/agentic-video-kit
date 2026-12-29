#!/usr/bin/env bash
#
# gen-agents-md.test.sh — tests for scripts/gen-agents-md.sh
#
# Usage: bash tests/gen-agents-md.test.sh
#
# The script writes next to itself, so each case runs a copy in a temp folder.
#
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

KIT="$PWD"
pass=0; fail=0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

ok()  { pass=$((pass + 1)); printf 'ok   %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf 'FAIL %s\n%s\n' "$1" "$2"; }
check() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1" "  expected: $3"$'\n'"  got: $2"; fi; }

fresh() {  # fresh NAME → sets d to a folder with the script and a CLAUDE.md
  d="$tmp/$1"; mkdir -p "$d/scripts"
  cp "$KIT/scripts/gen-agents-md.sh" "$d/scripts/"
  printf '# rules\n' > "$d/CLAUDE.md"
}
gen() { err=$(bash "$d/scripts/gen-agents-md.sh" "$@" 2>&1 >/dev/null); code=$?; }

fresh new; gen
check "no AGENTS.md: written" "$code $(tail -n 1 "$d/AGENTS.md")" "0 # rules"

printf '# rules v2\n' > "$d/CLAUDE.md"; gen
check "its own AGENTS.md: regenerated without --force" "$code $(tail -n 1 "$d/AGENTS.md")" "0 # rules v2"

for name in Claude Agentic; do
  fresh "$name"
  printf '<!--\n  CLAUDE.md is the single source of truth for %s Video Kit.\n-->\n' "$name" > "$d/AGENTS.md"; gen
  check "a file generated under the name $name Video Kit: regenerated" "$code $(tail -n 1 "$d/AGENTS.md")" "0 # rules"
done

fresh foreign; printf '# mine\n' > "$d/AGENTS.md"; gen
check "a foreign AGENTS.md: stops, file untouched" "$code $(cat "$d/AGENTS.md")" "1 # mine"
case "$err" in *"--force"*) ok "the refusal names --force on stderr" ;; *) bad "the refusal names --force on stderr" "  got: $err" ;; esac
gen --force
check "--force overwrites it" "$code $(tail -n 1 "$d/AGENTS.md")" "0 # rules"

fresh link; ln -s CLAUDE.md "$d/AGENTS.md"; gen
check "a symlink to CLAUDE.md: stops" "$code $(cat "$d/CLAUDE.md")" "1 # rules"
gen --force
check "--force replaces the symlink, CLAUDE.md is kept" "$code $(cat "$d/CLAUDE.md") $(tail -n 1 "$d/AGENTS.md")" "0 # rules # rules"

gen --frce
check "an unknown flag: usage error" "$code" "2"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
