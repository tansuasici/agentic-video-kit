#!/usr/bin/env bash
#
# branch-protect.sh — PreToolUse hook
# Blocks direct pushes to main/master branch
#
# Reads tool input from stdin (JSON with tool_name and tool_input)
#

set -euo pipefail

INPUT=$(cat)
HOOK_LIB="$(cd "$(dirname "$0")/lib" 2>/dev/null && pwd || true)"
# Fail closed: a safety hook that can't load its library must block, not
# silently no-op. Empty HOOK_LIB → lib/ missing → exit 2 (CLA-47).
if [ -z "$HOOK_LIB" ] || [ ! -f "$HOOK_LIB/json-parse.sh" ]; then
  echo "BLOCKED: $(basename "$0") cannot load .claude/hooks/lib/ — refusing to run fail-open. Reinstall kit hooks (re-run install.sh)." >&2
  exit 2
fi
# shellcheck source=lib/json-parse.sh
source "$HOOK_LIB/json-parse.sh"
# shellcheck source=lib/state-counter.sh
source "$HOOK_LIB/state-counter.sh"

ROOT="${CLAUDE_PROJECT_DIR:-$PWD}"

# Block messages go to stderr: on exit 2 Claude sees stderr only, stdout is dropped.
exec 1>&2

bump_branch_block() {
  bump_counter "$ROOT/.hook-state/hook-firings.json" "branch-protect"
}

TOOL_NAME=$(parse_json_field "tool_name")

# Only check Bash tool
[ "$TOOL_NAME" != "Bash" ] && exit 0

COMMAND=$(parse_json_field "command")
[ -z "$COMMAND" ] && exit 0

# `git push` possibly preceded by global options like `git -c key=val push`.
# Matching the prefix means `git -c color.ui=always push origin main` can't slip by.
GIT_PUSH='git\s+(-c\s+\S+\s+)*push'

# Judge each command segment on its own: cut the command at `&&`, `||`, `;`
# and `|`, so text after the push (a PR title, `--base main`) is never read as
# the push target. `git push -u origin feat/x && gh pr create --base main` is a
# feature-branch push.
#
# PUSHES has one push per line, and each check below runs once over all of them.
# A process per line is slow enough on a long command for the hook to time out,
# and a hook that times out doesn't block.
PUSHES=$(printf '%s\n' "$COMMAND" | awk '{ gsub(/&&|\|\||;|\|/, "\n"); print }' | grep -E "$GIT_PUSH" || true)
[ -z "$PUSHES" ] && exit 0

# Check for force push (check first — always block regardless of branch)
# Allow --force-with-lease (only overwrites if the remote matches expectations)
# but block --force and -f. A lease on one push doesn't cover another.
NO_LEASE=$(printf '%s\n' "$PUSHES" | grep -vE "${GIT_PUSH}\s+.*--force-with-lease" || true)
if matches "$NO_LEASE" -E "${GIT_PUSH}\s+.*--force|${GIT_PUSH}\s+.*-f\b"; then
  bump_branch_block
  echo "BLOCKED: Force push detected"
  echo ""
  echo "Force pushing can overwrite remote history."
  echo "Consider using --force-with-lease for a safer alternative,"
  echo "or get explicit approval from the user before force pushing."
  exit 2
fi

# Check for git push to a protected branch, named explicitly. Two shapes:
#   1. main/master as the final positional arg, regardless of how many options
#      precede it:  git push origin main | git push -u origin main |
#                   git push --set-upstream origin main
#   2. a refspec whose DESTINATION is protected:  HEAD:main | local:master |
#      main:main   (pushing TO main). `git push origin main:feature` is allowed —
#      that pushes local main to a feature branch, not to remote main.
if matches "$PUSHES" -E "${GIT_PUSH}\s+(\S+\s+)*(main|master)([[:space:]]|[;&|]|$)" \
  || matches "$PUSHES" -E "${GIT_PUSH}\s+.*:(main|master)([[:space:]]|[;&|]|$)"; then
  bump_branch_block
  echo "BLOCKED: Direct push to main/master branch"
  echo ""
  echo "Create a feature branch and open a PR instead:"
  echo "  git checkout -b feat/your-feature"
  echo "  git push -u origin feat/your-feature"
  exit 2
fi

# The two checks below depend on the current branch. If it can't be determined
# or isn't protected, allow the push.
CURRENT_BRANCH=$(git branch --show-current 2>/dev/null) || CURRENT_BRANCH=""
case "$CURRENT_BRANCH" in main|master) ;; *) exit 0 ;; esac

REASON=""
# `git push <remote> HEAD`
if matches "$PUSHES" -E "${GIT_PUSH}\s+\S+\s+HEAD\b"; then
  REASON="'git push <remote> HEAD' resolves to protected branch '$CURRENT_BRANCH'"
# Bare `git push` (no branch given). Tolerates `-u`/`--set-upstream` and an
# explicit remote: `git push`, `git push -u origin`.
elif matches "$PUSHES" -E "^\s*${GIT_PUSH}(\s+(-u|--set-upstream))?(\s+origin)?\s*$"; then
  REASON="You are on '$CURRENT_BRANCH' — bare 'git push' would push to protected branch"
fi
if [ -n "$REASON" ]; then
  bump_branch_block
  echo "BLOCKED: $REASON"
  echo ""
  echo "Create a feature branch and open a PR instead:"
  echo "  git checkout -b feat/your-feature"
  echo "  git push -u origin feat/your-feature"
  exit 2
fi

exit 0
