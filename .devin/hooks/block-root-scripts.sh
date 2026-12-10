#!/usr/bin/env bash
# block-root-scripts.sh — PreToolUse hook on exec. Blocks a command that runs a root
# package.json script or turbo; the user and CI run those. Reads the event JSON on stdin.
#
# The command is split at ; & | ( ) and newlines, and each part is judged by the program it
# runs, so a script name inside an argument (grep turbo package.json, a commit message) is
# not a hit. Wrappers are looked through: VAR=x, env, time, nohup, command, exec, eval, npx,
# pnpx, pnpm exec, pnpm dlx, a $(...) inside quotes and the string given to sh/bash/zsh -c.
# pnpm, npm and yarn are treated alike, and flags before the script name are skipped.
#
# A package's own script is allowed: pnpm with --filter, -F, -C or --dir, or after a cd
# into a folder of the repo in the same command.
#
# The reason names what the agent may run instead, so it has a way to check its work.
set -uo pipefail

node -e '
const SCRIPTS = /^(build-xpl|build|typecheck|lint|test:e2e|test|time:build|duplication|compliance-check|knip:fix|knip|clean:test|clean:all|clean|release|prepare|version|ithealth:codegen|visualise-bundle|gateway:dev:harbour:ithealth-api|gateway:dev:harbour|preview|start:chat-sidebar|start:frontend|start:mock-graphql-server|storybook:[a-z-]+)$/;
const REASON =
  "Root scripts and turbo are run by the user and CI, never by you. To check your work, run " +
  "the check: command of the item you are on, or one test file: " +
  "pnpm --filter <package> exec vitest run <file>. Do not run this another way.";
const SKIP = ["env", "time", "nohup", "command", "exec", "npx", "pnpx", "{", "!", "if", "then", "else", "do", "while"];
const SHELLS = ["sh", "bash", "zsh"];
const MANAGERS = ["pnpm", "npm", "yarn"];
const SCOPE = /^(--filter|-F|-C|--dir|--prefix)(=|$)/;
const SQ = "\x27";
const base = (t) => t.split("/").pop();

// The parts of a command, each a list of words with the quotes removed.
function parts(cmd) {
  const out = [[]];
  let word = null;
  let quote = null;
  const end = () => {
    if (word !== null) out[out.length - 1].push(word);
    word = null;
  };
  for (const c of cmd) {
    if (quote) {
      if (c === quote) quote = null;
      else word += c;
    } else if (c === SQ || c === "\"") {
      quote = c;
      word ??= "";
    } else if (";&|()`\n".includes(c)) {
      end();
      out.push([]);
    } else if (/\s/.test(c)) {
      end();
    } else {
      word = (word ?? "") + c;
    }
  }
  end();
  return out.filter((p) => p.length);
}

// Whether the words run a root script or turbo.
function runs(words, inPackage) {
  for (const w of words) {
    if (/\$\(|`/.test(w) && hit(w.replace(/\$\(/g, ";"), inPackage)) return true;
  }
  let i = 0;
  for (;;) {
    const w = words[i];
    if (w === undefined) return false;
    if (/^[A-Za-z_][A-Za-z0-9_]*=/.test(w)) i++;
    else if (w === "eval") return hit(words.slice(i + 1).join(" "), inPackage);
    else if (SHELLS.includes(base(w))) {
      const c = words.findIndex((x, k) => k > i && /^-[a-z]*c$/.test(x));
      return c > 0 && hit(words[c + 1] ?? "", inPackage);
    } else if (SKIP.includes(w)) {
      i++;
      while (words[i]?.startsWith("-")) i++;
    } else break;
  }
  if (base(words[i]) === "turbo") return true;
  if (!MANAGERS.includes(base(words[i]))) return false;
  i++;
  let scoped = false;
  const flags = () => {
    while (words[i]?.startsWith("-")) {
      if (SCOPE.test(words[i])) {
        scoped = true;
        if (!words[i].includes("=")) i++;
      }
      i++;
    }
  };
  flags();
  if (["exec", "dlx", "x"].includes(words[i])) return runs(words.slice(i + 1), inPackage);
  if (["run", "run-script"].includes(words[i])) {
    i++;
    flags();
  }
  return !scoped && !inPackage && SCRIPTS.test(words[i] ?? "");
}

// Whether any part of the command is a hit. After a cd into a folder of the repo, a pnpm
// call runs the script of that package.
function hit(cmd, inPackage) {
  for (const words of parts(cmd)) {
    if (words[0] === "cd") inPackage = !!words[1] && !/^(\/|~|\.\.|\$|-$|\.\/?$)/.test(words[1]);
    else if (runs(words, inPackage)) return true;
  }
  return false;
}

let s = "";
process.stdin.on("data", (d) => (s += d)).on("end", () => {
  let cmd = "";
  try { cmd = String(JSON.parse(s).tool_input?.command ?? ""); } catch {}
  if (hit(cmd, false)) console.log(JSON.stringify({ decision: "block", reason: REASON }));
});
'
exit 0
