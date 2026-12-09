#!/usr/bin/env bash
# skills-edit.sh — hook that names the skills covering a file straight after the agent edits
# it, so the code follows them while it is written, not after a review round.
#
# Usage (PostToolUse on the edit and write tools, event JSON on stdin):
#   .claude/settings.json   matcher "Edit|Write|MultiEdit"
#   .devin/hooks.v1.json    matcher "edit|write"
#
# Does nothing unless a build is active (spec-check.sh --start). The skills come from
# skills-for.sh: a regex rule is matched against the lines the build has added to the file
# so far. Each skill is named once per build; the ones already named are kept in
# .git/harness-build.skills, which --start clears. Says nothing when the edit brings no new
# skill, so most edits cost no tokens. Every naming is logged in plans/<task>/hooks.log.
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="${DEVIN_PROJECT_DIR:-${CLAUDE_PROJECT_DIR:-}}"
if [[ -z "$ROOT" ]] || ! cd "$ROOT"; then
  cat >/dev/null
  exit 0
fi

file="$(node -e '
let s = "";
process.stdin.on("data", (d) => (s += d)).on("end", () => {
  try { console.log(JSON.parse(s).tool_input?.file_path ?? ""); } catch {}
});
')"

MARKER="$(git rev-parse --absolute-git-dir 2>/dev/null)/harness-build"
START="$MARKER.start"
SKILLS="$MARKER.skills"
[[ -f "$MARKER" && -f "$START" ]] || exit 0

# The file as a path from the repo root. A file outside this repo, or under plans/, is not
# the build's code.
TOP="$(git rev-parse --show-toplevel)"
[[ "$file" == /* ]] || file="$ROOT/$file"
[[ -f "$file" ]] || exit 0
dir="$(dirname "$file")"
[[ "$(cd "$dir" && git rev-parse --show-toplevel 2>/dev/null)" == "$TOP" ]] || exit 0
rel="$(cd "$dir" && git rev-parse --show-prefix)$(basename "$file")"
[[ "$rel" == plans/* ]] && exit 0

cd "$TOP" || exit 0
touch "$SKILLS"
new="$("$HERE/../branch-review/skills-for.sh" "$(cat "$START")" --worktree "$rel" 2>/dev/null |
  grep '/SKILL\.md$' | grep -vxFf "$SKILLS")"
[[ -n "$new" ]] || exit 0
echo "$new" >>"$SKILLS"

names="$(echo "$new" | sed -E 's|.*/([^/]+)/SKILL\.md$|\1|' | paste -sd, -)"
echo "- $(date '+%F %H:%M') skills named for $rel: $names" >>"$(dirname "$(cat "$MARKER")")/hooks.log"

MSG="Skills that cover $rel:
$new
Read each one you have not read in this session. Then check the lines you changed in $rel against them, and fix what breaks one before the next edit." node -e '
console.log(JSON.stringify({
  hookSpecificOutput: { hookEventName: "PostToolUse", additionalContext: process.env.MSG },
}));
'
exit 0
