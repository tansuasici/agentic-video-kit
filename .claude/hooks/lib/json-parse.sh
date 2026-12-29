#!/usr/bin/env bash
#
# json-parse.sh — Shared JSON parsing for Agentic Video Kit hooks
#
# Usage: source this file after reading INPUT from stdin.
#
#   INPUT=$(cat)
#   HOOK_LIB="$(cd "$(dirname "$0")/lib" 2>/dev/null && pwd)"
#   source "$HOOK_LIB/json-parse.sh"
#
#   TOOL_NAME=$(parse_json_field "tool_name")
#   FILE_PATH=$(parse_json_field "file_path")
#

# Requires INPUT to be set by the calling script
: "${INPUT:?json-parse.sh: INPUT variable must be set before sourcing}"

parse_json_field() {
  local field="$1"
  if command -v jq &>/dev/null; then
    echo "$INPUT" | jq -r "(.tool_input.${field} // .${field}) // empty" 2>/dev/null || true
  elif command -v python3 &>/dev/null; then
    echo "$INPUT" | python3 -c "import sys,json;d=json.load(sys.stdin);v=d.get('tool_input',d);print(v.get('${field}',d.get('${field}','')))" 2>/dev/null || true
  else
    echo "$INPUT" | grep -oE "\"${field}\"[[:space:]]*:[[:space:]]*\"[^\"]*\"" | sed -n '1{s/.*:[[:space:]]*"//;s/"$//;p;}' || true
  fi
}

# matches TEXT GREP_ARGS... — whether grep finds a match in TEXT.
#
# Not `echo "$TEXT" | grep -q`: grep -q stops at the first match, so with a long
# TEXT the writer gets SIGPIPE, and under pipefail the match counts as a miss.
# Not `grep -q <<< "$TEXT"` either: that needs a temp file, and is a miss when
# none can be written. A guard hook lets the command through on a miss.
matches() {
  local text="$1"
  shift
  (set +o pipefail; printf '%s\n' "$text" 2>/dev/null | grep -q "$@")
}
