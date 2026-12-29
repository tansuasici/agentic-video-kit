#!/usr/bin/env bash
#
# uninstall.sh — remove Agentic Video Kit from a product repo
#
#   bash uninstall.sh [TARGET_DIR] [flags]
#
# Removes only the files the kit installs (listed from this kit checkout), and
# only while they still match the kit's copy or an earlier release's. Your own CLAUDE.md, skills, agents
# and hooks stay, also under a name the kit uses. The project files
# (CLAUDE.project.md, EDIT_MAP.md, linear.md) hold your work and stay too.
#
# Flags:
#   --dry-run        Show what would be removed; change nothing
#   --remove-project Also delete CLAUDE.project.md, EDIT_MAP.md and linear.md
#   --keep-project   Keep them (the default; still accepted)
#   --force          Remove without confirmation
#
set -euo pipefail

SRC="$(cd "$(dirname "$0")" && pwd)"
TARGET="$PWD"; DRYRUN=0; REMOVE_PROJECT=0; FORCE=0
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRYRUN=1; shift ;;
    --remove-project) REMOVE_PROJECT=1; shift ;;
    --keep-project) REMOVE_PROJECT=0; shift ;;
    --force) FORCE=1; shift ;;
    -h|--help) sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) echo "Unknown flag: $1" >&2; exit 2 ;;
    *) TARGET="$1"; shift ;;
  esac
done

TARGET="$(cd "$TARGET" 2>/dev/null && pwd || echo "$TARGET")"
if [ "$SRC" = "$TARGET" ]; then
  echo "uninstall: refusing to uninstall the kit from its own checkout." >&2
  exit 2
fi

# Files are removed by name, and another Agentic kit uses the same names for its
# CLAUDE.md and hooks. Removing them here would switch that kit's checks off.
# Each kit is two files only it ships, as in install.sh.
for pair in DESIGN_MAP.md:.claude/hooks/motion-gate.sh .claude/hooks/secret-scan.sh:.claude/hooks/commit-gate.sh MANUSCRIPT_MAP.md:.claude/hooks/citation-gate.sh MARKETING_MAP.md:.claude/hooks/publish-gate.sh; do
  mark="${pair%%:*}"; hook="${pair#*:}"
  [ -e "$TARGET/$mark" ] && [ -e "$TARGET/$hook" ] || continue
  echo "uninstall: this folder also has another Agentic kit ($mark and $hook). Nothing was removed." >&2
  echo "Both kits use CLAUDE.md and the same hook names, so this would delete that kit's rules and hooks too." >&2
  echo "To remove this kit and keep the other: move $mark out of the folder, rerun this without --remove-project (the overlay files are shared), move $mark back, then rerun the other kit's install.sh with --force (the Code kit's with --upgrade) to restore its files. EDIT_MAP.md stays, so delete it if you no longer want it." >&2
  exit 2
done

# Kit-managed files, file by file, from the kit's own tree.
managed=( "CLAUDE.md" )
while IFS= read -r f; do managed+=( "${f#"$SRC"/}" ); done < <(
  find "$SRC/.claude/agents" "$SRC/.claude/hooks" "$SRC/.claude/skills" -type f 2>/dev/null | sort
)
if [ -d "$SRC/agent_docs" ]; then
  while IFS= read -r f; do managed+=( "${f#"$SRC"/}" ); done < <(find "$SRC/agent_docs" -type f | sort)
fi

# Checksums of what earlier releases installed, so their files can go without an
# upgrade first. Files only they had are candidates too.
RELEASED="$SRC/.kit-released.sha256"
if [ -f "$RELEASED" ]; then
  while IFS= read -r rel; do
    [ "$rel" != ".claude/settings.json" ] && [ ! -e "$SRC/$rel" ] && managed+=( "$rel" )
  done < <(cut -c67- "$RELEASED" | sort -u)
fi

sum_of() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum < "$1"; else shasum -a 256 < "$1"; fi 2>/dev/null | cut -c1-64
}
# is_kits REL: the target's REL is this kit's copy, or exactly what a release installed
is_kits() {
  cmp -s "$SRC/$1" "$TARGET/$1" && return 0
  local sum
  [ -f "$RELEASED" ] && [ -f "$TARGET/$1" ] && sum=$(sum_of "$TARGET/$1") && [ -n "$sum" ] \
    && grep -qxF "$sum  $1" "$RELEASED"
}

# Any other file is the user's own (a plain install never replaces it), edited,
# or from a version that isn't in the list: keep it and say so.
to_remove=(); kept=(); keep_lib=0
for rel in "${managed[@]}"; do
  [ -e "$TARGET/$rel" ] || continue
  if is_kits "$rel"; then
    to_remove+=( "$rel" )
  else
    kept+=( "$rel" )
    # A kept safety hook without its lib/ blocks every command.
    case "$rel" in
      .claude/hooks/lib/*) ;;
      .claude/hooks/*) grep -qE 'json-parse\.sh|state-counter\.sh|emit\.sh' "$TARGET/$rel" && keep_lib=1 ;;
    esac
  fi
done
overlay=( "CLAUDE.project.md" "EDIT_MAP.md" "linear.md" )
[ "$REMOVE_PROJECT" = "1" ] && to_remove+=( "${overlay[@]}" )

# settings.json goes only if it is still exactly what the kit installed.
SETTINGS_NOTE=""
if [ -e "$TARGET/.claude/settings.json" ]; then
  if is_kits ".claude/settings.json"; then
    to_remove+=( ".claude/settings.json" )
  else
    SETTINGS_NOTE="  keep    .claude/settings.json (changed since install; remove the kit's \"hooks\" entries by hand)"
  fi
fi

echo ""
echo "Agentic Video Kit uninstall → $TARGET"
[ "$DRYRUN" = "1" ] && echo "  (dry run)"
echo ""
n=0
for rel in ${to_remove[@]+"${to_remove[@]}"}; do
  [ -e "$TARGET/$rel" ] || continue
  if [ "$keep_lib" = "1" ] && [[ "$rel" == .claude/hooks/lib/* ]]; then
    echo "  keep    $rel (a hook that stays needs it)"; continue
  fi
  echo "  remove  $rel"; n=$((n + 1))
done
if [ "${#kept[@]}" -gt 0 ]; then
  for rel in "${kept[@]}"; do echo "  keep    $rel (not this kit's copy)"; done
  echo "  Kept files are yours, edited, or from another kit version. If they are from another version, run install.sh --upgrade first, then this again; otherwise delete by hand what you don't want."
fi
if [ "$REMOVE_PROJECT" = "0" ]; then
  for rel in "${overlay[@]}"; do
    [ -e "$TARGET/$rel" ] && echo "  keep    $rel (your project file; --remove-project deletes it)"
  done
fi
[ -n "$SETTINGS_NOTE" ] && echo "$SETTINGS_NOTE"
[ -d "$TARGET/.kit-backup" ] && echo "  keep    .kit-backup/ (your earlier copies of files an install or upgrade changed)"
[ -d "$TARGET/.hook-state" ] && echo "  remove  .hook-state/"
[ "$n" = "0" ] && [ ! -d "$TARGET/.hook-state" ] && { echo "  nothing to remove"; exit 0; }

if [ "$DRYRUN" = "1" ]; then echo ""; echo "Dry run — nothing removed."; exit 0; fi
if [ "$FORCE" = "0" ]; then
  printf "\nProceed? [y/N] "; read -r ans || ans=n
  case "$ans" in y|Y|yes) ;; *) echo "Aborted."; exit 0 ;; esac
fi

for rel in ${to_remove[@]+"${to_remove[@]}"}; do
  [ "$keep_lib" = "1" ] && [[ "$rel" == .claude/hooks/lib/* ]] && continue
  rm -f "${TARGET:?}/$rel"
done
rm -rf "${TARGET:?}/.hook-state"
# Drop directories the kit created, but only once they are empty.
find "$TARGET/.claude" "$TARGET/agent_docs" -depth -type d -empty -delete 2>/dev/null || true
echo ""
echo "Removed."
