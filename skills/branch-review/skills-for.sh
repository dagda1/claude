#!/usr/bin/env bash
# skills-for.sh — prints the skills that apply to a set of changed files, one per line.
# Usage: skills-for.sh <from> <target> <file>...    (or pipe file names on stdin)
#        skills-for.sh <from> --worktree <file>...  the files as they are on disk, committed or not
# Rules come from skill-globs.txt next to this script. AGENTS.md always applies.
# A rule with a regex matches only when a line that `git diff <from> <target>` adds to the
# file matches the regex. A rule with @added matches only a file the diff adds or renames.
set -euo pipefail
shopt -s extglob

MAP="$(dirname "$0")/skill-globs.txt"
[[ -f "$MAP" ]] || { echo "no glob map: $MAP" >&2; exit 1; }

(($# >= 2)) || { echo "usage: skills-for.sh <from> <target> <file>..." >&2; exit 64; }
FROM="$1" TARGET="$2"
shift 2
files=("$@")
if ((!$#)); then while IFS= read -r f; do [[ -n "$f" ]] && files+=("$f"); done; fi
((${#files[@]})) || { echo "no files given" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# The lines the diff adds to file number $1, cached so each file is diffed once. With
# --worktree as the target the diff runs from <from> to the file on disk, and every line of
# a file git does not track yet counts as added.
added() {
  local out="$TMP/$1" file="${files[$1]}"
  if [[ ! -f "$out" ]]; then
    if [[ "$TARGET" != --worktree ]]; then
      git diff "$FROM" "$TARGET" -- "$file"
    elif git ls-files --error-unmatch -- "$file" >/dev/null 2>&1; then
      git diff "$FROM" -- "$file"
    else
      sed 's/^/+/' "$file"
    fi | grep '^+[^+]' >"$out" || true
  fi
  echo "$out"
}

# Whether file number $1 is added or renamed to its path. With --worktree, a file <from> does
# not have counts as added.
is_added() {
  local file="${files[$1]}"
  if [[ "$TARGET" == --worktree ]]; then ! git cat-file -e "$FROM:$file" 2>/dev/null; return; fi
  local out="$TMP/new-paths"
  [[ -f "$out" ]] || git diff --name-only --diff-filter=AR -M "$FROM" "$TARGET" >"$out"
  grep -qxF -- "$file" "$out"
}

{
  echo "AGENTS.md"
  while read -r glob skill regex; do
    [[ -z "$glob" || "$glob" == \#* ]] && continue
    for i in "${!files[@]}"; do
      # shellcheck disable=SC2053 # $glob is a pattern on purpose
      [[ "${files[$i]}" == $glob ]] || continue
      if [[ "$regex" == "@added" ]]; then
        is_added "$i" || continue
      elif [[ -n "$regex" ]]; then
        grep -qE -- "$regex" "$(added "$i")" || continue
      fi
      echo ".claude/skills/$skill/SKILL.md"
      break
    done
  done <"$MAP"
} | awk '!seen[$0]++'
