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

# edit <file>: the context the hook returns for an edit of the file; empty when it says nothing.
edit() {
  printf '{"tool_input":{"file_path":"%s"}}' "$1" |
    DEVIN_PROJECT_DIR="$REPO" "$SCRIPT" |
    node -e '
let s = "";
process.stdin.on("data", (d) => (s += d)).on("end", () => {
  if (s.trim()) console.log(JSON.parse(s).hookSpecificOutput.additionalContext);
});
'
}
# gate <file>: the reason the gate blocks an edit of the file with; empty when it allows it.
gate() {
  printf '{"tool_input":{"file_path":"%s"}}' "$1" |
    DEVIN_PROJECT_DIR="$REPO" "$SCRIPT" --gate |
    node -e '
let s = "";
process.stdin.on("data", (d) => (s += d)).on("end", () => {
  if (s.trim()) console.log(JSON.parse(s).reason);
});
'
}
# reads <skill>: the agent reads the skill.
reads() {
  printf '{"tool_input":{"file_path":"%s/.devin/skills/%s/SKILL.md"}}' "$REPO" "$1" |
    DEVIN_PROJECT_DIR="$REPO" "$SCRIPT" --read
}
# blocked <name> <reason> <skill>: the gate blocked the edit and asked for the skill.
blocked() {
  if grep -qx ".devin/skills/$3/SKILL.md" <<<"$2"; then pass "$1"; else fail "$1: $2"; fi
}
# silent <name> <output>: the hook said nothing.
silent() {
  if [[ -z "$2" ]]; then pass "$1"; else fail "$1: $2"; fi
}
# has <name> <output> <skill>: the output names the skill.
has() {
  if grep -qx ".devin/skills/$3/SKILL.md" <<<"$2"; then pass "$1"; else fail "$1: no $3"; fi
}
# lacks <name> <output> <skill>: the output does not name the skill.
lacks() {
  if grep -qx ".devin/skills/$3/SKILL.md" <<<"$2"; then fail "$1: has $3"; else pass "$1"; fi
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
has "with no build the first edit names the skills" "$out" no-defensive-fallbacks
silent "with no build a second edit says nothing" "$(edit src/util.ts)"
blocked "an unread skill blocks the next edit" "$(gate src/other.ts)" no-defensive-fallbacks
silent "a file under plans/ is never blocked" "$(gate plans/task/spec.md)"
reads no-defensive-fallbacks
out="$(gate src/other.ts)"
blocked "one skill still unread blocks" "$out" no-boolean-params
lacks "a skill that was read is not asked for again" "$out" no-defensive-fallbacks
reads no-boolean-params
silent "every skill read allows the edit" "$(gate src/other.ts)"

# A compaction forgets what was read. The gate gives up after three blocks in a row.
echo '{}' | DEVIN_PROJECT_DIR="$REPO" "$SCRIPT" --forget
blocked "after a compaction the skills are read again" "$(gate src/other.ts)" no-boolean-params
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
has "TS file names no-defensive-fallbacks" "$out" no-defensive-fallbacks
has "first edit names no-boolean-params" "$out" no-boolean-params
lacks "TS file skips testing" "$out" testing
if grep -qx 'AGENTS.md' <<<"$out"; then fail "AGENTS.md is not named"; else pass "AGENTS.md is not named"; fi
if grep -q '^Skills that cover src/util.ts:$' <<<"$out"; then pass "the message names the file"; else fail "the message names the file: $out"; fi
if grep -q 'skills named for src/util.ts: .*no-defensive-fallbacks' plans/task/hooks.log; then pass "the naming is logged in hooks.log"; else fail "the naming is logged in hooks.log"; fi

# A skill is named once per build.
silent "a second edit of the file says nothing" "$(edit src/util.ts)"
echo 'export const three = 3;' >>src/other.ts
silent "another file with the same skills says nothing" "$(edit src/other.ts)"

# A new file counts as all added; an absolute path works.
printf '%s\n' "import { useQuery } from '@tanstack/react-query';" 'export const New = () => null;' "export const fallback = (a?: string) => a ?? 'x';" >src/New.tsx
out="$(edit "$REPO/src/New.tsx")"
has "new component names component-architecture" "$out" component-architecture
has "import in a new file names api-calls" "$out" api-calls
lacks "a skill already named is not named again" "$out" no-defensive-fallbacks
blocked "in a build an unread skill blocks the next edit" "$(gate src/util.ts)" component-architecture
if grep -q 'edit blocked (1 of 3), unread: .*component-architecture' plans/task/hooks.log; then pass "the block is logged in hooks.log"; else fail "the block is logged in hooks.log"; fi

# A regex rule needs a line the build added.
echo 'export const More = () => null;' >>src/Old.tsx
start
out="$(edit src/Old.tsx)"
has "starting the build again names the skills again" "$out" component-architecture
lacks "import from before the build skips api-calls" "$out" api-calls

echo
if ((fails)); then echo "$fails failed"; exit 1; fi
echo "all passed"
