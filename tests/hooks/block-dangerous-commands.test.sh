#!/usr/bin/env bash
#
# block-dangerous-commands.test.sh — tests for .claude/hooks/block-dangerous-commands.sh
#
# Usage: bash tests/hooks/block-dangerous-commands.test.sh
#
# Commands are only passed to the hook as JSON, never run.
#
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1

KIT="$PWD"
HOOK="$KIT/.claude/hooks/block-dangerous-commands.sh"
pass=0; fail=0

proj=$(mktemp -d); nolib=$(mktemp -d)
trap 'rm -rf "$proj" "$nolib"' EXIT

# run COMMAND → "exit=N|stdout=...|stderr=..."
run() {
  local json out err code tmp
  json=$(python3 -c 'import json,sys; print(json.dumps({"tool_name":"Bash","tool_input":{"command":sys.argv[1]}}))' "$1")
  tmp=$(mktemp)
  out=$(printf '%s' "$json" | CLAUDE_PROJECT_DIR="$proj" "$HOOK" 2>"$tmp"); code=$?
  err=$(cat "$tmp"); rm -f "$tmp"
  printf 'exit=%s|stdout=%s|stderr=%s' "$code" "$out" "$err"
}

ok()  { pass=$((pass + 1)); printf 'ok   %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf 'FAIL %s\n%s\n' "$1" "$2"; }
blocks() {  # command reason
  local r; r=$(run "$1")
  case "$r" in
    "exit=2|stdout=|stderr=BLOCKED: $2"*) ok "blocks: $1" ;;
    *) bad "blocks: $1" "  expected exit 2, empty stdout, stderr 'BLOCKED: $2'"$'\n'"  got: $r" ;;
  esac
}
allows() {
  local r; r=$(run "$1")
  if [ "$r" = "exit=0|stdout=|stderr=" ]; then ok "allows: $1"; else bad "allows: $1" "  got: $r"; fi
}

# ---- recursive deletes -------------------------------------------------------

blocks 'rm -rf /'                       "Recursive delete on root directory"
blocks 'rm -rf /*'                      "Recursive delete on root directory"
blocks 'rm -rf -- /'                    "Recursive delete on root directory"
blocks 'sudo rm -rf /etc/nginx'         "Recursive delete on a system directory"
blocks 'rm -r -f /usr'                  "Recursive delete on a system directory"
blocks 'rm --recursive --force /Library' "Recursive delete on a system directory"
blocks 'rm -rf ~'                       "Recursive delete on home directory"
blocks 'rm -rf ~/Documents'             "Recursive delete on home directory"
# shellcheck disable=SC2016  # literal $HOME is the point
blocks 'rm -rf $HOME'                   "Recursive delete on home directory"
blocks 'rm -rf /Users/someone'          "Recursive delete on home directory"
blocks 'rm -rf .'                       "Recursive delete on current directory"
blocks 'rm -rf *'                       "Recursive delete with wildcard"
blocks 'rm -rf --no-preserve-root /x'   "rm --no-preserve-root"

# A target counts wherever it stands and whatever follows it.
blocks 'rm -rf / 2>/dev/null'           "Recursive delete on root directory"
blocks 'rm -rf / > log'                 "Recursive delete on root directory"
blocks 'rm -rf / tmp'                   "Recursive delete on root directory"
blocks 'rm -rf / # clean up'            "Recursive delete on root directory"
blocks 'rm -rf dist /'                  "Recursive delete on root directory"
blocks 'rm -rf "/"'                     "Recursive delete on root directory"
blocks "rm -rf '/'"                     "Recursive delete on root directory"
blocks '(rm -rf /)'                     "Recursive delete on root directory"
blocks 'rm -Rf /'                       "Recursive delete on root directory"
blocks 'rm -v -rf /'                    "Recursive delete on root directory"
blocks 'rm -rf //'                      "Recursive delete on root directory"
blocks 'rm -rf dist /etc'               "Recursive delete on a system directory"
blocks 'rm -rf "/usr"'                  "Recursive delete on a system directory"
blocks 'rm -rf ~/'                      "Recursive delete on home directory"
blocks 'rm -rf ~/Documents/ 2>/dev/null' "Recursive delete on home directory"
# shellcheck disable=SC2016  # literal $HOME is the point
blocks 'rm -rf "$HOME"/'                "Recursive delete on home directory"
blocks 'rm -rf /Users/someone/'         "Recursive delete on home directory"
blocks 'rm -rf . x'                     "Recursive delete on current directory"
blocks 'rm -rf ./'                      "Recursive delete on current directory"
blocks 'rm -rf ./*'                     "Recursive delete on current directory"
blocks 'rm -rf ..'                      "Recursive delete on current directory"
blocks 'git rm -r --cached . && rm -rf /' "Recursive delete on root directory"

allows 'rm -rf dist > /dev/null'
allows 'rm -rf dist 2>/dev/null'
allows 'rm -rf dist 2> /dev/null && ls /'
allows 'rm -rf dist # frees space in / and .'
allows 'rm -rf dist build .next .cache'
allows 'rm -rf ../other/dist'
allows 'rm -rf "./my dist"'
allows 'rm -rf ~/proj/dist/'
allows 'rm -f /tmp/a.log'
allows 'git rm -r --cached .'
allows 'confirm -r .'
allows 'rm -rf node_modules'
allows 'rm -rf ./dist'
allows 'rm -rf ~/proj/dist'
allows 'rm -rf /tmp/build'
allows 'rm -rf /Users/someone/app/node_modules'
allows 'rm notes.txt'

# ---- git, SQL, docker, permissions ------------------------------------------

blocks 'git reset --hard HEAD~1'        "git reset --hard"
blocks 'git clean -fd'                  "git clean -fd"
blocks 'git clean -d -f'                "git clean -fd"
blocks 'psql -c "drop table users"'     "SQL DROP"
blocks 'mysql -e "TRUNCATE TABLE logs"' "SQL TRUNCATE"
blocks 'docker system prune -a'         "Docker system prune -a"
blocks 'sudo chmod -R 777 /'            "Recursive permission change"
blocks 'chown -R me /usr/local'         "Recursive permission change"
blocks 'chmod -R 777 / 2>/dev/null'     "Recursive permission change"
allows 'git reset --soft HEAD~1'
allows 'git clean -n'
allows 'chmod -R 755 /var/www/app'
allows 'docker system prune'

# ---- long commands -----------------------------------------------------------
# A match must hold however much text follows or precedes it.

filler=$(printf 'echo filler line %05d\n' {1..6000})  # over 100 KB
if [ "${#filler}" -gt 102400 ]; then ok "the filler is over 100 KB"; else bad "the filler is over 100 KB" "  ${#filler} bytes"; fi
blocks_long() {  # label command reason
  local r; r=$(run "$2")
  case "$r" in
    "exit=2|stdout=|stderr=BLOCKED: $3"*) ok "$1" ;;
    *) bad "$1" "  got: ${r:0:200}" ;;
  esac
}
for c in 'rm -rf /' 'git reset --hard'; do
  case "$c" in rm*) why="Recursive delete on root directory" ;; *) why="git reset --hard" ;; esac
  blocks_long "blocks: $c, then 100 KB more" "$c"$'\n'"$filler" "$why"
  blocks_long "blocks: 100 KB, then $c"      "$filler"$'\n'"$c" "$why"
done
r=$(run "$filler")
if [ "$r" = "exit=0|stdout=|stderr=" ]; then ok "allows: 100 KB of harmless commands"; else bad "allows: 100 KB of harmless commands" "  got: ${r:0:200}"; fi

# ---- no temp file can be written (full disk, read-only sandbox) ----------------
# Only exit 2 blocks. A file size limit of 0 makes every file write fail.

nofile() {  # COMMAND DIR → "exit=N|stdout=|stderr=..."
  local json err code
  json=$(python3 -c 'import json,sys; print(json.dumps({"tool_name":"Bash","tool_input":{"command":sys.argv[1]}}))' "$1")
  err=$(printf '%s' "$json" | (trap '' XFSZ; ulimit -f 0; cd "$2" && CLAUDE_PROJECT_DIR="$2" "$HOOK") 2>&1 >/dev/null); code=$?
  printf 'exit=%s|stdout=|stderr=%s' "$code" "$err"
}
if (trap '' XFSZ; ulimit -f 0; echo x > "$nolib/probe") 2>/dev/null; then bad "file writes fail in this test" "  a write went through"; else ok "file writes fail in this test"; fi
for c in 'rm -rf /' 'git reset --hard' 'psql -c "drop table users"'; do
  r=$(nofile "$c" "$proj")
  case "$r" in "exit=2|"*"BLOCKED: "*) ok "blocks without temp files: $c" ;; *) bad "blocks without temp files: $c" "  got: $r" ;; esac
done
r=$(nofile 'ls' "$proj")
if [ "$r" = "exit=0|stdout=|stderr=" ]; then ok "allows without temp files: ls"; else bad "allows without temp files: ls" "  got: $r"; fi

# ---- other input -------------------------------------------------------------

out=$(printf '{"tool_name":"Write","tool_input":{"command":"git reset --hard"}}' | CLAUDE_PROJECT_DIR="$proj" "$HOOK" 2>&1); code=$?
if [ "$code" -eq 0 ] && [ -z "$out" ]; then ok "non-Bash tools are ignored"; else bad "non-Bash tools are ignored" "  got exit=$code: $out"; fi

run 'git reset --hard' >/dev/null
if grep -q '"block-dangerous-commands"' "$proj/.hook-state/hook-firings.json" 2>/dev/null; then
  ok "a block bumps the firing counter"
else
  bad "a block bumps the firing counter" "  no counter in $proj/.hook-state/hook-firings.json"
fi

cp "$HOOK" "$nolib/block-dangerous-commands.sh"
r=$(HOOK="$nolib/block-dangerous-commands.sh"; run 'ls')
case "$r" in
  "exit=2|stdout=|stderr=BLOCKED: "*"cannot load .claude/hooks/lib/"*) ok "missing lib/ fails closed, on stderr" ;;
  *) bad "missing lib/ fails closed, on stderr" "  got: $r" ;;
esac

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
