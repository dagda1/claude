#!/usr/bin/env bash
# Install this repo's skills, agents, hooks and permissions into a project for Claude Code.
# Usage: ./install.sh /path/to/project
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT="${1:?usage: ./install.sh /path/to/project}"
PROJECT="$(cd "$PROJECT" && pwd)"

mkdir -p "$PROJECT/.claude"

# Link a file or folder from this repo into the project. A real file or folder already
# there is left alone, with a note.
link() {
  local src="$1" dest="$2"
  if [ -e "$dest" ] && [ ! -L "$dest" ]; then
    echo "NOTE: $dest exists and is not a link — merge $src into it yourself."
  else
    ln -sfn "$src" "$dest"
  fi
}

# Add a dev dependency to the project's root package.json with the project's package manager.
add_dev_dependency() {
  local package="$1"
  if [ -f "$PROJECT/pnpm-workspace.yaml" ]; then
    (cd "$PROJECT" && pnpm add -D -w "$package")
  elif [ -f "$PROJECT/pnpm-lock.yaml" ]; then
    (cd "$PROJECT" && pnpm add -D "$package")
  else
    (cd "$PROJECT" && npm install -D "$package")
  fi
}

# Add a script to the project's root package.json. An existing script of that name is left alone.
add_script() {
  local name="$1" command="$2"
  if [ "$(cd "$PROJECT" && npm pkg get "scripts.$name")" = "{}" ]; then
    (cd "$PROJECT" && npm pkg set "scripts.$name=$command")
    echo "Added the $name script to $PROJECT/package.json."
  fi
}

# Skills run as slash commands: /spec, /build, /retro, /branch-review, /pr-message.
link "$REPO/skills" "$PROJECT/.claude/skills"
link "$REPO/agents" "$PROJECT/.claude/agents"

# Remove links left by the old workflows/ install.
if [ -d "$PROJECT/.claude/commands" ]; then
  find "$PROJECT/.claude/commands" -type l -lname "$REPO/workflows/*" -delete
  rmdir "$PROJECT/.claude/commands" 2>/dev/null || true
fi

# Shared permissions and the hooks for /spec and /build: the Stop hook that keeps /build
# working while a check fails, and the hooks that write plans/<task>/log.md.
# Per-project extras go in .claude/settings.local.json, which is not committed.
link "$REPO/.claude/settings.json" "$PROJECT/.claude/settings.json"

# AGENTS.md is the canonical per-project context file; CLAUDE.md links to it.
if [ ! -e "$PROJECT/AGENTS.md" ]; then
  cp "$REPO/templates/AGENTS.md" "$PROJECT/AGENTS.md"
  echo "Created $PROJECT/AGENTS.md from template — edit it for this project."
fi
if [ ! -e "$PROJECT/CLAUDE.md" ]; then
  ln -s AGENTS.md "$PROJECT/CLAUDE.md"
elif [ ! -L "$PROJECT/CLAUDE.md" ]; then
  echo "NOTE: $PROJECT/CLAUDE.md exists as a regular file — merge it into AGENTS.md and replace with: ln -sf AGENTS.md CLAUDE.md"
fi

# jscpd finds copied code for /branch-review: the config, and jscpd as a dev dependency.
if [ ! -e "$PROJECT/.jscpd.json" ]; then
  cp "$REPO/templates/.jscpd.json" "$PROJECT/.jscpd.json"
  echo "Created $PROJECT/.jscpd.json from template — add this project's generated folders to its ignore list."
fi
if [ -f "$PROJECT/package.json" ] && ! grep -q '"jscpd"' "$PROJECT/package.json"; then
  add_dev_dependency jscpd
fi
if ! grep -qxF '/jscpd-report/' "$PROJECT/.gitignore" 2>/dev/null; then
  printf '\n# jscpd output\n/jscpd-report/\n' >>"$PROJECT/.gitignore"
fi

# knip finds unused files, exports and dependencies: the config, knip as a dev dependency,
# and the root package.json scripts.
if [ ! -e "$PROJECT/knip.json" ]; then
  cp "$REPO/templates/knip.json" "$PROJECT/knip.json"
  echo "Created $PROJECT/knip.json from template — edit its entry, ignore and ignoreDependencies lists for this project."
fi
if [ -f "$PROJECT/package.json" ]; then
  if [ "$(cd "$PROJECT" && npm pkg get devDependencies.knip)" = "{}" ]; then
    add_dev_dependency knip
  fi
  add_script knip "knip"
  add_script knip:fix "knip --fix --fix-type files,exports,types --allow-remove-files -F --no-exit-code"
fi

# Task files in plans/ are not committed, except retro.md.
if ! grep -qxF '/plans/*/*' "$PROJECT/.gitignore" 2>/dev/null; then
  printf '\n# /spec and /build task files; only retro.md is committed\n/plans/*/*\n!/plans/*/retro.md\n' >>"$PROJECT/.gitignore"
  echo "Added plans/ rules to $PROJECT/.gitignore."
fi

echo "Installed into $PROJECT/.claude:"
ls -la "$PROJECT/.claude"
echo
echo "Restart any running Claude Code session in $PROJECT to pick up the skills and hooks."
