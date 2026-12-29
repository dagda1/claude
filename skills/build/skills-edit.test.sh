#!/usr/bin/env bash
# skills-edit.test.sh — tests skills-edit.sh against the real skill-globs.txt.
# Usage: skills-edit.test.sh    (exit 0 when every check passes)
# It builds a throwaway git repo and sends the hook its events, without a build and in one.
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$HERE/skills-edit.sh"

fails=0
pass() { echo "ok   $1"; }
fail() { echo "FAIL $1"; fails=$((fails + 1)); }

# hook <mode>: runs the hook in a mode, with the event JSON on stdin.
hook() {
  env -u DEVIN_PROJECT_DIR CLAUDE_PROJECT_DIR="$REPO" "$SCRIPT" "$@"
}
# edit <file>: the context the hook returns for an edit of the file; empty when it says nothing.
edit() {
  printf '{"tool_input":{"file_path":"%s"}}' "$1" | hook |
    node -e '
let s = "";
process.stdin.on("data", (d) => (s += d)).on("end", () => {
  if (s.trim()) console.log(JSON.parse(s).hookSpecificOutput.additionalContext);
});
'
}
# gate <file>: the reason the gate denies an edit of the file with; empty when it allows it.
gate() {
  printf '{"tool_input":{"file_path":"%s"}}' "$1" | hook --gate |
    node -e '
let s = "";
process.stdin.on("data", (d) => (s += d)).on("end", () => {
  if (!s.trim()) return;
  const out = JSON.parse(s).hookSpecificOutput;
  if (out.hookEventName === "PreToolUse" && out.permissionDecision === "deny") console.log(out.permissionDecisionReason);
});
'
}
# reads <skill>...: the agent reads each skill file with the Read tool.
reads() {
  local skill
  for skill in "$@"; do
    printf '{"tool_name":"Read","tool_input":{"file_path":"%s/.claude/skills/%s/SKILL.md"}}' "$REPO" "$skill" | hook --read
  done
}
# blocked <name> <reason> <skill>: the gate blocked the edit and asked for the skill.
blocked() {
  if grep -qx ".claude/skills/$3/SKILL.md" <<<"$2"; then pass "$1"; else fail "$1: $2"; fi
}
# silent <name> <output>: the hook said nothing.
silent() {
  if [[ -z "$2" ]]; then pass "$1"; else fail "$1: $2"; fi
}
# has <name> <output> <skill>: the output names the skill.
has() {
  if grep -qx ".claude/skills/$3/SKILL.md" <<<"$2"; then pass "$1"; else fail "$1: no $3"; fi
}
# lacks <name> <output> <skill>: the output does not name the skill.
lacks() {
  if grep -qx ".claude/skills/$3/SKILL.md" <<<"$2"; then fail "$1: has $3"; else pass "$1"; fi
}

REPO="$(mktemp -d)"
OUTSIDE="$(mktemp)"
trap 'rm -rf "$REPO" "$OUTSIDE"' EXIT
cd "$REPO" || exit 1
git init -q
git config user.email test@example.com
git config user.name test
mkdir -p src plans/task
echo 'export const one = 1;' >src/util.ts
echo 'export const zero = 0;' >src/other.ts
printf '%s\n' "import { useQuery } from '@tanstack/react-query';" 'export const Old = () => null;' >src/Old.tsx
printf '%s\n' '# task' '' 'Status: approved' '' '- [ ] 1. It adds.' >plans/task/spec.md
printf '%s\n' '# task' '' '## Items' '' '- 1. It adds.' '  - check: `true`' >plans/task/llm.md
git add -A && git commit -qm one
start() { "$HERE/spec-check.sh" --start plans/task/spec.md >/dev/null; }

# No build is active: the skills are named once per session, and the next edit waits for them.
echo 'export const two = 2;' >>src/util.ts
out="$(edit src/util.ts)"
has "with no build the first edit names the skills" "$out" code-error-handling
silent "with no build a second edit says nothing" "$(edit src/util.ts)"
blocked "an unread skill blocks the next edit" "$(gate src/other.ts)" code-error-handling
silent "a file under plans/ is never blocked" "$(gate plans/task/spec.md)"
reads code-error-handling
out="$(gate src/other.ts)"
blocked "one skill still unread blocks" "$out" code-style-defaults
lacks "a skill that was read is not asked for again" "$out" code-error-handling

# A skill counts as read through the Skill tool, or a command that prints its SKILL.md.
printf '{"tool_name":"Skill","tool_input":{"skill":"code-style-defaults"}}' | hook --read
lacks "the Skill tool counts as a read" "$(gate src/other.ts)" code-style-defaults
printf '{"tool_name":"Bash","tool_input":{"command":"cd .claude/skills; cat code-trust-the-types/SKILL.md"}}' | hook --read
lacks "a command that prints the file counts as a read" "$(gate src/other.ts)" code-trust-the-types
printf '{"tool_name":"Read","tool_input":{"file_path":"/home/someone/claude/skills/code-test-colocation/SKILL.md"}}' | hook --read
lacks "a read through the linked folder counts" "$(gate src/other.ts)" code-test-colocation
reads code-no-defensive-fallbacks review-secret-scanning
silent "every skill read allows the edit" "$(gate src/other.ts)"

# A compaction forgets what was read. The gate gives up after three blocks in a row.
echo '{}' | hook --forget
blocked "after a compaction the skills are read again" "$(gate src/other.ts)" code-style-defaults
gate src/other.ts >/dev/null
gate src/other.ts >/dev/null
silent "the gate gives up after three blocks" "$(gate src/other.ts)"
silent "and stays open" "$(gate src/other.ts)"

start

# Files that are not the build's code.
silent "a file under plans/ says nothing" "$(edit plans/task/spec.md)"
silent "a file outside the repo says nothing" "$(edit "$OUTSIDE")"
silent "a missing file says nothing" "$(edit src/gone.ts)"

# The first edit of a file names its skills; AGENTS.md is not a skill.
out="$(edit src/util.ts)"
has "TS file names code-error-handling" "$out" code-error-handling
has "first edit names review-secret-scanning" "$out" review-secret-scanning
lacks "TS file skips frontend-testing" "$out" frontend-testing
if grep -qx 'AGENTS.md' <<<"$out"; then fail "AGENTS.md is not named"; else pass "AGENTS.md is not named"; fi
if grep -q '^Skills that cover src/util.ts:$' <<<"$out"; then pass "the message names the file"; else fail "the message names the file: $out"; fi
if grep -q 'skills named for src/util.ts: .*code-error-handling' plans/task/hooks.log; then pass "the naming is logged in hooks.log"; else fail "the naming is logged in hooks.log"; fi

# A skill is named once per build.
silent "a second edit of the file says nothing" "$(edit src/util.ts)"
echo 'export const three = 3;' >>src/other.ts
silent "another file with the same skills says nothing" "$(edit src/other.ts)"

# A new file counts as all added; an absolute path works.
printf '%s\n' "import { useQuery } from '@tanstack/react-query';" 'export const New = () => null;' >src/New.tsx
out="$(edit "$REPO/src/New.tsx")"
has "new component names frontend-react-typescript" "$out" frontend-react-typescript
has "import in a new file names frontend-react-query" "$out" frontend-react-query
lacks "a skill already named is not named again" "$out" review-secret-scanning
blocked "in a build an unread skill blocks the next edit" "$(gate src/util.ts)" frontend-react-typescript
if grep -q 'edit blocked (1 of 3), unread: .*frontend-react-typescript' plans/task/hooks.log; then pass "the block is logged in hooks.log"; else fail "the block is logged in hooks.log"; fi

# A test file names the test skills, so a test written in /spec is covered too.
printf '%s\n' "import { expect, it } from 'vitest';" "it('adds', () => expect(1 + 1).toBe(2));" >src/util.test.ts
out="$(edit src/util.test.ts)"
has "a test file names frontend-testing" "$out" frontend-testing
has "a test file names no-tautological-tests" "$out" no-tautological-tests

# A regex rule needs a line the build added.
echo 'export const more = 1;' >>src/Old.tsx
start
out="$(edit src/Old.tsx)"
has "starting the build again names the skills again" "$out" frontend-react-typescript
lacks "import from before the build skips frontend-react-query" "$out" frontend-react-query

echo
if ((fails)); then echo "$fails failed"; exit 1; fi
echo "all passed"
