#!/usr/bin/env bash
#
# upgrade.test.sh — install.sh --upgrade and --force leave the user's files safe
#
# Usage: bash tests/upgrade.test.sh
#
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

KIT="$PWD"
HOOKS=.claude/hooks
pass=0; fail=0
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

ok()  { pass=$((pass + 1)); printf 'ok   %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf 'FAIL %s\n%s\n' "$1" "$2"; }
check() { local label="$1"; shift; if "$@"; then ok "$label"; else bad "$label" "  failed: $*"$'\n'"  output: $out"; fi; }
gone()     { [ ! -e "$1" ]; }
is_mine()  { [ "$(cat "$1" 2>/dev/null)" = "mine" ]; }
is_kits()  { cmp -s "$KIT/$1" "$d/$1"; }
says()     { [[ "$out" == *"$1"* ]]; }
fresh()    { d=$(mktemp -d "$work/repo.XXXXXX"); }
install()  { out=$(bash "$KIT/install.sh" "$d" "$@" 2>&1); code=$?; }
backup_of() { find "$d/.kit-backup" -path "*/$1" 2>/dev/null | sed -n 1p; }
snapshot() { (cd "$d" && find . -type f -exec cksum {} + | LC_ALL=C sort); }

for flag in --upgrade --force; do
  # ---- a project with its own files, the kit never installed -----------------
  fresh; mkdir -p "$d/$HOOKS"
  for f in CLAUDE.md linear.md EDIT_MAP.md CLAUDE.project.md "$HOOKS/branch-protect.sh" "$HOOKS/my-hook.sh"; do
    printf 'mine\n' > "$d/$f"
  done
  printf '{"permissions": {"allow": ["Bash(ls)"]}}\n' > "$d/.claude/settings.json"
  cp "$d/.claude/settings.json" "$work/settings"
  before=$(snapshot); install "$flag" --dry-run
  check "$flag --dry-run changes nothing" [ "$(snapshot)" = "$before" ]
  check "$flag --dry-run names what it would back up" says "would back up and replace  $HOOKS/branch-protect.sh"

  install "$flag"
  for f in CLAUDE.md linear.md EDIT_MAP.md CLAUDE.project.md "$HOOKS/my-hook.sh"; do
    check "$flag: your own $f stays" is_mine "$d/$f"
  done
  check "$flag: says the CLAUDE.md is yours" says "keep (your own file)   CLAUDE.md"
  check "$flag: a hook under a kit name is replaced" is_kits "$HOOKS/branch-protect.sh"
  check "$flag: after a backup" is_mine "$(backup_of "$HOOKS/branch-protect.sh")"
  check "$flag: settings.json is backed up before the merge" cmp -s "$work/settings" "$(backup_of .claude/settings.json)"
  check "$flag: and keeps your permissions" grep -qF 'Bash(ls)' "$d/.claude/settings.json"
  check "$flag: the backups are listed" says "Your earlier copies are in .kit-backup/"
  before=$(snapshot); install "$flag"
  check "$flag again: nothing changes, no second backup" [ "$(snapshot)" = "$before" ]

  # ---- the kit's own CLAUDE.md, edited ---------------------------------------
  fresh; install; printf 'my rule\n' >> "$d/CLAUDE.md"; install "$flag"
  check "$flag: an edited kit CLAUDE.md is updated" is_kits CLAUDE.md
  check "$flag: after a backup with your edit" grep -qx "my rule" "$(backup_of CLAUDE.md)"

  # ---- a clean install -------------------------------------------------------
  fresh; install; before=$(snapshot); install "$flag"
  check "$flag on a clean install changes nothing" [ "$code$(snapshot)" = "0$before" ]
  check "$flag on a clean install makes no backup" gone "$d/.kit-backup"

  fresh; install "$flag"
  check "$flag in an empty folder installs" is_kits CLAUDE.md
done

# ---- symlinks ----------------------------------------------------------------

fresh; mkdir -p "$d/$HOOKS"; printf 'mine\n' > "$work/shared.sh"; ln -s "$work/shared.sh" "$d/$HOOKS/branch-protect.sh"
install --upgrade
check "a symlinked hook: the file it points at is untouched" is_mine "$work/shared.sh"
check "and the link is replaced by the kit's hook" is_kits "$HOOKS/branch-protect.sh"

# ---- two backups, then uninstall ----------------------------------------------

fresh; install
for n in 1 2; do printf 'edit %s\n' "$n" >> "$d/CLAUDE.md"; install --upgrade; done
check "two runs keep two backups" [ "$(find "$d/.kit-backup" -name CLAUDE.md | wc -l | tr -d ' ')" = "2" ]
git -C "$d" init -q
check "backups stay out of git status" [ -z "$(git -C "$d" status --porcelain | grep kit-backup)" ]
out=$(bash "$KIT/uninstall.sh" "$d" --force 2>&1)
check "uninstall keeps the backups" [ -n "$(backup_of CLAUDE.md)" ]
check "and lists them" says "keep    .kit-backup/"

# ---- from 0.1.0, the last release under the old name (Claude Video Kit) -------

old="$work/old"; mkdir "$old"
if git archive v0.1.0 2>/dev/null | tar -x -C "$old" 2>/dev/null && [ -e "$old/install.sh" ]; then
  fresh; out=$(bash "$old/install.sh" "$d" 2>&1); printf 'mine\n' > "$d/EDIT_MAP.md"
  check "0.1.0 is installed under the old name" says "Claude Video Kit"
  install --upgrade
  check "0.1.0, then --upgrade: exits 0" [ "$code" = "0" ]
  differ=""
  for f in CLAUDE.md $(git ls-files "$HOOKS"); do is_kits "$f" || differ="$differ $f"; done
  check "every kit file is the new one" [ -z "$differ" ]
  check "your EDIT_MAP.md stays" is_mine "$d/EDIT_MAP.md"
  check "each hook is wired once" [ "$(jq '[.hooks[][].hooks[].command] | length - (unique | length)' "$d/.claude/settings.json")" = "0" ]
  out=$(bash "$KIT/uninstall.sh" "$d" --force 2>&1); code=$?
  check "then uninstall: exits 0" [ "$code" = "0" ]
  check "no kit file is left" gone "$d/CLAUDE.md"
  check "no .claude folder is left" gone "$d/.claude"
  check "your EDIT_MAP.md still stays" is_mine "$d/EDIT_MAP.md"

  # ---- uninstall 0.1.0 with this version, no upgrade in between ----------------
  old_install() { fresh; bash "$old/install.sh" "$d" >/dev/null 2>&1; }
  old_uninstall() { out=$(bash "$KIT/uninstall.sh" "$d" --force 2>&1); code=$?; }
  left() { (cd "$d" && find . -type f | LC_ALL=C sort | tr '\n' ' '); }
  old_install; old_uninstall
  check "0.1.0, uninstall without an upgrade: only the project files stay" \
    [ "$code $(left)" = "0 ./CLAUDE.project.md ./EDIT_MAP.md ./linear.md " ]
  old_install; printf 'my rule\n' >> "$d/CLAUDE.md"; printf '# mine\n' >> "$d/$HOOKS/prompt-router.sh"; old_uninstall
  check "an edited 0.1.0 CLAUDE.md stays" grep -qx "my rule" "$d/CLAUDE.md"
  check "an edited 0.1.0 hook stays, with the lib it needs" [ -e "$d/$HOOKS/prompt-router.sh" -a -e "$d/$HOOKS/lib/json-parse.sh" ]
  check "the unedited 0.1.0 hooks go" gone "$d/$HOOKS/branch-protect.sh"
  old_install; cp "$old/$HOOKS/session-start.sh" "$d/$HOOKS/branch-protect.sh"; old_uninstall
  check "a kit file under another kit file's name stays" [ -e "$d/$HOOKS/branch-protect.sh" ]

  # every release in the list: each file it installed has a checksum
  for tag in $(git tag --list 'v[0-9]*'); do
    [ "$tag" = "v$(cut -d' ' -f1 VERSION)" ] && continue
    rm -rf "$work/rel"; mkdir "$work/rel"; git archive "$tag" | tar -x -C "$work/rel"
    unlisted=""
    for f in $(cd "$work/rel" && find CLAUDE.md .claude -type f); do
      grep -qF "$(shasum -a 256 < "$work/rel/$f" | cut -c1-64)  $f" .kit-released.sha256 || unlisted="$unlisted $f"
    done
    check "$tag: every installed file is in .kit-released.sha256$unlisted" [ -z "$unlisted" ]
  done
else
  bad "0.1.0 can be unpacked" "  tag v0.1.0 is missing here; run: git fetch --tags"
fi

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
