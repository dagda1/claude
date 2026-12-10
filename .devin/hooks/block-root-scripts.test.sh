#!/usr/bin/env bash
# block-root-scripts.test.sh — tests block-root-scripts.sh.
# Usage: block-root-scripts.test.sh    (exit 0 when every check passes)
set -uo pipefail

SCRIPT="$(cd "$(dirname "$0")" && pwd)/block-root-scripts.sh"
fails=0

# verdict <command>: "block" when the hook blocks the command, else "allow".
verdict() {
  local out
  out="$(CMD="$1" node -e 'console.log(JSON.stringify({ tool_input: { command: process.env.CMD } }))' | bash "$SCRIPT")"
  if grep -q '"decision":"block"' <<<"$out"; then echo block; else echo allow; fi
}
# check <block|allow> <command>
check() {
  if [[ "$(verdict "$2")" == "$1" ]]; then echo "ok   $1: $2"; else echo "FAIL want $1: $2"; fails=$((fails + 1)); fi
}

# Root scripts and turbo, however they are spelled.
check block 'pnpm build'
check block 'pnpm run lint'
check block 'pnpm test'
check block 'pnpm -w build'
check block 'pnpm --workspace-root run typecheck'
check block 'pnpm -r build'
check block 'pnpm storybook:frontend'
check block 'npm run build'
check block 'yarn test'
check block 'turbo run build'
check block 'npx turbo build'
check block 'pnpm exec turbo build'
check block 'pnpm --filter app exec turbo build'
check block './node_modules/.bin/turbo run build'
check block 'CI=1 pnpm build'
check block 'env CI=1 pnpm build'
check block 'git status && pnpm build'
check block 'git status; pnpm test | tail -5'
check block 'sh -c "pnpm build"'
check block "bash -lc 'pnpm test'"
check block 'eval "pnpm build"'
check block 'echo "$(pnpm build)"'
check block 'out=$(pnpm test 2>&1)'
check block 'cd "$DEVIN_PROJECT_DIR" && pnpm build'
check block 'cd .. && pnpm build'

# A package script, one test file, and commands that only mention a script.
check allow 'pnpm --filter @app/frontend exec vitest run src/a.test.tsx'
check allow 'pnpm exec vitest run'
check allow 'pnpm --filter app build'
check allow 'pnpm -F app test'
check allow 'pnpm -C apps/frontend test'
check allow 'cd apps/frontend && pnpm test'
check allow 'pnpm install'
check allow 'pnpm test:watch'
check allow 'npm view react version'
check allow 'cat turbo.json'
check allow 'grep -n turbo package.json'
check allow 'ls node_modules/.bin/turbo'
check allow "git log --grep='pnpm build'"
check allow 'git commit -m "fix: pnpm build no longer fails"'
check allow 'echo "run pnpm test yourself"'
check allow '.devin/skills/build/spec-check.sh plans/task/spec.md'

echo
if ((fails)); then echo "$fails failed"; exit 1; fi
echo "all passed"
