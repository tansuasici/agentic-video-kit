#!/usr/bin/env bash
#
# released-sums.sh — checksums of the files each release installed
#
#   bash scripts/released-sums.sh          write .kit-released.sha256
#   bash scripts/released-sums.sh --check  exit 1 if a release is missing from it
#
# uninstall.sh reads the list to recognise an unedited file from an earlier
# version. Needs the release tags: git fetch --tags
#
set -euo pipefail
cd "$(dirname "$0")/.."
LIST=.kit-released.sha256

# list TAG...: "checksum  path" for the files install.sh copies and may remove
list() {
  local tag tmp
  for tag in "$@"; do
    tmp=$(mktemp -d)
    git archive "$tag" | tar -x -C "$tmp"
    # find fails when a release lacks one of these paths; that is fine
    (cd "$tmp" && { find CLAUDE.md .claude/agents .claude/hooks .claude/skills .claude/settings.json agent_docs \
      -type f 2>/dev/null || true; } | while IFS= read -r f; do shasum -a 256 "$f"; done)
    rm -rf "$tmp"
  done | LC_ALL=C sort -u -k2 -k1,1
}

tags=(); while IFS= read -r t; do tags+=( "$t" ); done < <(git tag --list 'v[0-9]*')
[ "${#tags[@]}" -gt 0 ] || { echo "released-sums: no release tags here; run: git fetch --tags" >&2; exit 1; }

case "${1:-}" in
  "") all=$(list "${tags[@]}"); printf '%s\n' "$all" > "$LIST"; echo "wrote $LIST (${tags[*]})" ;;
  --check)
    # The tag of the current version may be newer than the commit it points at.
    current="v$(cut -d' ' -f1 VERSION)"; past=()
    for t in "${tags[@]}"; do [ "$t" = "$current" ] || past+=( "$t" ); done
    want=$(list ${past[@]+"${past[@]}"}); all=$(list "${tags[@]}")  # not in <( ), which hides a failure
    missing=$(LC_ALL=C comm -23 <(LC_ALL=C sort <<< "$want") <(LC_ALL=C sort "$LIST"))
    unknown=$(LC_ALL=C comm -13 <(LC_ALL=C sort <<< "$all") <(LC_ALL=C sort "$LIST"))
    if [ -n "$missing$unknown" ]; then
      echo "$LIST doesn't match the release tags. Run: bash scripts/released-sums.sh" >&2
      exit 1
    fi
    echo "$LIST covers every earlier release" ;;
  *) echo "usage: $0 [--check]" >&2; exit 2 ;;
esac
