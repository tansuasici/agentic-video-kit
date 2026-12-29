#!/usr/bin/env bash
#
# uninstall.test.sh — uninstall.sh removes the kit's files and keeps the user's
#
# Usage: bash tests/uninstall.test.sh
#
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

KIT="$PWD"
pass=0; fail=0
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

ok()  { pass=$((pass + 1)); printf 'ok   %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf 'FAIL %s\n%s\n' "$1" "$2"; }
# check LABEL TEST… → the test command holds; prints the last output if not
check() { local label="$1"; shift; if "$@"; then ok "$label"; else bad "$label" "  failed: $*"$'\n'"  output: $out"; fi; }
gone()    { [ ! -e "$1" ]; }
is_mine() { [ "$(cat "$1" 2>/dev/null)" = "mine" ]; }
says()    { [[ "$out" == *"$1"* ]]; }
fresh()   { mktemp -d "$work/repo.XXXXXX"; }
install()   { out=$(bash "$KIT/install.sh" "$@" 2>&1); }
uninstall() { out=$(printf 'y\n' | bash "$KIT/uninstall.sh" "$@" 2>&1); code=$?; }

# ---- the user's own CLAUDE.md ------------------------------------------------

d=$(fresh); printf 'mine\n' > "$d/CLAUDE.md"
uninstall "$d"
check "no kit here: your CLAUDE.md stays" is_mine "$d/CLAUDE.md"
check "and it exits 0 with nothing to remove" [ "$code $(says 'nothing to remove' && echo yes)" = "0 yes" ]

d=$(fresh); printf 'mine\n' > "$d/CLAUDE.md"
install "$d"; uninstall "$d"
check "install then uninstall: your CLAUDE.md stays" is_mine "$d/CLAUDE.md"
check "and is listed as kept" says "keep    CLAUDE.md"
check "the kit's own files are gone" gone "$d/.claude"
check "the project files stay" [ -e "$d/EDIT_MAP.md" ]

d=$(fresh); printf 'mine\n' > "$d/CLAUDE.md"
install "$d"; uninstall "$d" --force
check "--force skips the prompt, not the check" is_mine "$d/CLAUDE.md"

d=$(fresh); install "$d"; printf 'one more rule\n' >> "$d/CLAUDE.md"
uninstall "$d"
check "a kit CLAUDE.md you edited stays" grep -q "one more rule" "$d/CLAUDE.md"

# ---- hooks -------------------------------------------------------------------

d=$(fresh); mkdir -p "$d/.claude/hooks"; printf 'mine\n' > "$d/.claude/hooks/branch-protect.sh"
install "$d"; uninstall "$d"
check "your own hook under a kit name stays" is_mine "$d/.claude/hooks/branch-protect.sh"
check "lib/ goes when no kept hook uses it" gone "$d/.claude/hooks/lib"

d=$(fresh); install "$d"; printf '# tweak\n' >> "$d/.claude/hooks/branch-protect.sh"
uninstall "$d"
out=$(printf '{"tool_name":"Bash","tool_input":{"command":"ls"}}' | CLAUDE_PROJECT_DIR="$d" bash "$d/.claude/hooks/branch-protect.sh" 2>&1); code=$?
check "an edited kit hook stays with its lib/ and still runs" [ "$code" -eq 0 ]
check "unedited hooks are gone" gone "$d/.claude/hooks/session-start.sh"

# ---- project files -----------------------------------------------------------

for flag in "" --force --keep-project; do
  d=$(fresh); printf 'mine\n' > "$d/linear.md"; install "$d"; printf 'mine\n' > "$d/EDIT_MAP.md"
  uninstall "$d" ${flag:+"$flag"}
  check "uninstall ${flag:-without flags}: your linear.md stays" is_mine "$d/linear.md"
  check "uninstall ${flag:-without flags}: your EDIT_MAP.md stays" is_mine "$d/EDIT_MAP.md"
done
check "and they are listed as kept" says "keep    linear.md"

d=$(fresh); install "$d"; uninstall "$d" --remove-project --dry-run
check "--remove-project --dry-run removes nothing" [ -e "$d/linear.md" ]

# ---- an untouched install ----------------------------------------------------

d=$(fresh); install "$d"
uninstall "$d" --dry-run
check "--dry-run removes nothing" [ -e "$d/CLAUDE.md" ]
uninstall "$d" --remove-project
check "--remove-project removes an untouched install completely" [ -z "$(ls -A "$d")" ]

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
