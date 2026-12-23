---
name: spec
description: Agree a spec for a piece of work and write its failing acceptance tests, ready for /build. This is the only conversation before the build.
triggers:
  - user
---

# Spec

The task is the current branch (`git branch --show-current`), which is also the folder name. If it is `dev`, stop and say so.

Everything for the task lives in `plans/<task>/`. This skill writes two files and the acceptance tests: `spec.md` for the user (only the items, as short checkboxes) and `llm.md` for the build (everything else). `/build` runs in a new session with no conversation, so the two files must hold everything the build needs.

## Steps

1. **Folder.** `mkdir -p plans/<task>`. If `plans/<task>/spec.md` exists with `Status: draft`, read it and `llm.md`, and carry on from the `## Current` section of `llm.md`, then `## Open`, without asking again about anything it settles.

2. **Ask what the task is.** Ask the user to describe it, and search nothing and read no code before they answer. Every point their answer leaves open is a question for them; never fill it in yourself.

3. **Interview.** First read the test skills listed in step 5. Then invoke the `grilling` skill and follow it until its frontier is empty, finding facts yourself and putting only decisions to the user. The tree must settle:
   - the behaviour, item by item,
   - what is out of scope,
   - the seams each item is tested at (the `tdd` skill: test only at agreed seams),
   - the one command that proves each item done, or, for a visual item, the story the user approves it in.

   Ask about a seam only when the test skills leave it open.

   Write both files as you go, in the formats below, because the two files are the record of the interview and a new session must be able to resume from them alone:
   - When the user answers a round, put every decision it settles (as `grilling` defines it) in them, in one edit, before you ask the next round.
   - When you verify a fact, add it to `## Facts` in `llm.md` straight away.
   - Keep the questions still to be asked under `## Open`, and the questions of the round you have asked, with what the user has said about them so far, under `## Current`; a resumed session asks that round again before anything under `## Open`.

   When a bug fix changes what the user sees, ask whether it needs a story that shows the fixed state. A story is only for the user to look at: it is never an item, has no check and no test, and never stands in for a check a test could make. If they agree, it goes under `## Stories` in `llm.md`. Never ask how a story is tested or checked.

   A visual item is one no test can see without faking the browser, such as layout. It has a `visual:` line naming its story instead of a check, and is visual only when the user agrees no honest test exists. When it cannot be settled in text, build its story and try solutions in it with the user; the picked code stays for `/build` to review.

   If a design screenshot is supplied, go through it element by element before approval; each element that is new, or differs from ours, becomes an item that names it.

4. **Finish both files.** `## Current` and `## Open` in `llm.md` must be empty; delete them. Each item in `llm.md` has exactly one `check:` command or exactly one `visual:` line; an item with neither is not ready, so go back to the interview rather than invent one.

   Put every fact you verified about the code during the interview under `## Facts` in `llm.md`, with the file and line where you found it. Write the fact itself ("`status` in `api/types.ts:42` is `'open' | 'closed'`"), not how to find it, so `/build` does not have to find it again; only verified facts, because a guessed fact is worse than none. Say how each is verified, taking each as far as is cheap:

   1. `file:line`: you read it at that line.
   2. `walked`: you followed the code path and the wrong case cannot happen.
   3. `ran`: you ran code that proves it (a command, a script, or a test), and the output is in `llm.md`.

   A fact that an item's safety depends on must be `ran`.

   For each item, search `@intact/core`, `packages/component-library` and the feature package for a helper, hook, schema or component it can reuse, and record each hit under `## Facts` as `reuse: <symbol> from <package> — <file:line>`, so `/build` uses it by name and writes none of its own. An item with no hit says `reuse: none found in <places searched>`.

5. **Write the acceptance tests.** One test per item with a check, at the agreed seam; a visual item has no test. This is the outer loop that defines done (the red → green loop for each item happens in `/build`). Before you write a test, read `tdd/SKILL.md` and the `testing` skill in `.devin/skills/`. Expected values come from the spec, never from the code.

6. **Review the tests.** First run `git add -N <new test files>` so `git diff` shows them (this commits nothing). Then use the `reviewer` subagent: give it the test files, the same test skills, and the uncommitted diff from the branch's merge base (`git diff $(git merge-base origin/dev HEAD)`). It reviews against the skills only, because it did not write the tests. Write its findings to `plans/<task>/test-review.md` and act on each as the `branch-review` skill's "Keeping the report current" describes: delete a fixed finding, and give one you leave a `Result: Open — <what the fix would break>` line. Repeat the review on the fixes until it reports no Required findings, at most three rounds.

7. **Prove they fail.** Run `.devin/skills/build/spec-check.sh plans/<task>/spec.md`. Every item with a check must report `FAIL` for the right reason (the behaviour is missing, not a typo or a missing import); a check that passes now proves nothing, so fix it. A visual item reports `VISUAL`. When no item has a test, skip steps 6 and 7's test work and link no test files or `test-review.md` in step 8.

8. **Stop for approval.** Commit nothing, before or after approval. Any text you write comes first, then the line "Reply `approved` to approve the spec, or say what to change.", then the links to `spec.md`, each test file and `test-review.md`, one per line. The links are the last thing in the message; write nothing after them. When they approve, change `Status: draft` to `Status: approved` and tell them to start a new session on this branch with `/build`. If they want changes, make them and repeat from step 6.

## spec.md format

The user reads only this file. Each item is one short line of what the user will see, with no file names, reasons or detail.

```markdown
# <task>

Status: draft

- [ ] 1. Starring a group card stays on the page.
- [ ] 2. ...
```

## llm.md format

```markdown
# <task>

## Goal

<One or two sentences: what changes for the user of the code.>

## Out of scope

- <What this task does not do.>

## Facts

- <A fact about the code that the build needs.> — <file:line | walked | ran: command and output>

## Items

- 1. <The detail the build needs for item 1 of spec.md.>
  - check: `<command that fails now and passes when the item is done>`
  - test: `<path to the acceptance test>`
- 2. <Detail for a visual item.>
  - visual: <story file and export>

## Stories

- <Story file and export>: <the state it shows>.

## Current

- <A question of the round under discussion, and what the user has said about it so far.>

## Open

- <A decision not yet put to the user.>
```

Item numbers in `llm.md` match `spec.md`. Omit `## Stories` when the user asked for no story. Every story a `visual:` line names is listed under `## Stories`.

A check is one shell command run from the repo root, for example `pnpm --filter @app/frontend exec vitest run src/pages/Results/Results.test.tsx`, kept to the one test file so it is fast.

`/build` ticks items in `spec.md` (`[x]`) and may mark one blocked (`[!]` with a `blocked:` line under it) when the check or test itself is wrong. Nothing else changes after approval.
