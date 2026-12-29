#!/usr/bin/env bash
# skills-edit.sh — hooks that name the skills covering a file straight after the agent edits
# it, and block the next edit until the agent has read them, so the code follows the skills
# while it is written, not after a review round.
#
# Usage (from .claude/settings.json, event JSON on stdin):
#   skills-edit.sh           PostToolUse, matcher "Edit|Write|MultiEdit": name the skills for the file
#   skills-edit.sh --read    PostToolUse, matcher "Read|Bash|Skill": record each skill the agent reads
#   skills-edit.sh --gate    PreToolUse, matcher "Edit|Write|MultiEdit": block while a named skill is unread
#   skills-edit.sh --forget  PostCompact: forget what was read, so the gate asks again
#
# The skills come from skills-for.sh. While a build is active (spec-check.sh --start) a regex
# rule is matched against the lines the build has added to the file, each skill is named once
# per build (.git/harness-build.skills, which --start clears) and every naming is logged in
# plans/<task>/hooks.log. With no build, the lines are those the branch adds since the remote's default branch
# and each skill is named once per session (.git/harness-session.<id>.skills).
#
# What the agent has read is kept per session (.git/harness-session.<id>.read): a new
# session, or a compaction, has to read the named skills again. The gate gives up after
# MAX_GATE blocks in a row, so a read the hook cannot see never stops the work for good.
# Says nothing when an edit brings no new skill, so most edits cost no tokens.
set -uo pipefail

MAX_GATE=3
HERE="$(cd "$(dirname "$0")" && pwd)"
MODE="${1:-name}"
ROOT="${CLAUDE_PROJECT_DIR:-}"
if [[ -z "$ROOT" ]] || ! cd "$ROOT"; then
  cat >/dev/null
  exit 0
fi

# Three lines from the event: the session id, the file of an edit, and every skill the tool
# input reads: a SKILL.md path in a read or a command, or the name given to the Skill tool.
{
  read -r sid
  read -r file
  read -r reads
} < <(node -e '
let s = "";
process.stdin.on("data", (d) => (s += d)).on("end", () => {
  let e = {};
  try { e = JSON.parse(s); } catch {}
  const one = (t) => String(t ?? "").replace(/\s+/g, " ").trim();
  const input = JSON.stringify(e.tool_input ?? {});
  const names = [...input.matchAll(/([\w-]+)\/SKILL\.md/g)].map((m) => m[1]);
  if (e.tool_name === "Skill") names.push(String(e.tool_input?.skill ?? "").split(/[:\/]/).pop());
  const read = [...new Set(names.filter(Boolean))].map((n) => `.claude/skills/${n}/SKILL.md`);
  console.log(one(e.session_id).replace(/[^\w-]/g, ""));
  console.log(one(e.tool_input?.file_path));
  console.log(read.join(" "));
});
')

GITDIR="$(git rev-parse --absolute-git-dir 2>/dev/null)" || exit 0
TOP="$(git rev-parse --show-toplevel)"
MARKER="$GITDIR/harness-build"
SESSION="$GITDIR/harness-session.${sid:-none}"
READ="$SESSION.read"
GATE="$SESSION.gate"
[[ "$file" == /* || -z "$file" ]] || file="$ROOT/$file"

cd "$TOP" || exit 0
if [[ -f "$MARKER" && -f "$MARKER.start" ]]; then
  SKILLS="$MARKER.skills"
  FROM="$(cat "$MARKER.start")"
  LOG="$(dirname "$(cat "$MARKER")")/hooks.log"
else
  SKILLS="$SESSION.skills"
  BASE="$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null)"
  FROM="$(git merge-base "${BASE:-origin/HEAD}" HEAD 2>/dev/null || git rev-parse HEAD 2>/dev/null)"
  LOG=""
fi
log() {
  [[ -n "$LOG" ]] && echo "- $(date '+%F %H:%M') $1" >>"$LOG"
  return 0
}

case "$MODE" in
  --read)
    # shellcheck disable=SC2086 # one path per word
    [[ -n "$reads" ]] && printf '%s\n' $reads >>"$READ"
    exit 0
    ;;
  --forget)
    rm -f "$READ" "$GATE"
    exit 0
    ;;
  --gate)
    [[ "${file#"$TOP"/}" == plans/* ]] && exit 0
    [[ -s "$SKILLS" ]] || exit 0
    touch "$READ"
    unread="$(grep -vxFf "$READ" "$SKILLS")"
    if [[ -z "$unread" ]]; then
      rm -f "$GATE"
      exit 0
    fi
    blocks=$(($(cat "$GATE" 2>/dev/null || echo 0) + 1))
    if ((blocks > MAX_GATE)); then
      echo "$unread" >>"$READ"
      rm -f "$GATE"
      log "skills gate gave up after $MAX_GATE blocks, unread: $(echo "$unread" | paste -sd, -)"
      exit 0
    fi
    echo "$blocks" >"$GATE"
    log "edit blocked ($blocks of $MAX_GATE), unread: $(echo "$unread" | paste -sd, -)"
    REASON="Read these skills before you edit, then check the code you have already written against them:
$unread" node -e '
console.log(JSON.stringify({
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "deny",
    permissionDecisionReason: process.env.REASON,
  },
}));
'
    exit 0
    ;;
esac

# The file as a path from the repo root. A file outside this repo, or under plans/, is not
# the task's code.
[[ -n "$FROM" && -f "$file" ]] || exit 0
dir="$(dirname "$file")"
[[ "$(cd "$dir" && git rev-parse --show-toplevel 2>/dev/null)" == "$TOP" ]] || exit 0
rel="$(cd "$dir" && git rev-parse --show-prefix)$(basename "$file")"
[[ "$rel" == plans/* ]] && exit 0

find "$GITDIR" -maxdepth 1 -name 'harness-session.*' -mtime +7 -delete 2>/dev/null
touch "$SKILLS"
new="$("$HERE/../branch-review/skills-for.sh" "$FROM" --worktree "$rel" 2>/dev/null |
  grep '/SKILL\.md$' | grep -vxFf "$SKILLS")"
[[ -n "$new" ]] || exit 0
echo "$new" >>"$SKILLS"

names="$(echo "$new" | sed -E 's|.*/([^/]+)/SKILL\.md$|\1|' | paste -sd, -)"
log "skills named for $rel: $names"

MSG="Skills that cover $rel:
$new
Read each one you have not read in this session. Then check the lines you changed in $rel against them, and fix what breaks one. The next edit is blocked until you have read them." node -e '
console.log(JSON.stringify({
  hookSpecificOutput: { hookEventName: "PostToolUse", additionalContext: process.env.MSG },
}));
'
exit 0
