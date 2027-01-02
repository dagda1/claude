---
name: spec
description: Agree a spec for a piece of work and write its failing acceptance tests, ready for /build. This is the only conversation before the build.
disable-model-invocation: true
---

# Spec

The task is the current branch (`git branch --show-current`), which is also the folder name. If it is the base branch, stop and say so. The base branch is the remote's default branch: `git symbolic-ref --short refs/remotes/origin/HEAD | sed 's|^origin/||'`.

Everything for the task lives in `plans/<task>/`. This skill writes two files and the acceptance tests: `spec.md` for the user (only the items, as short checkboxes) and `llm.md` for the build (everything else). `/build` runs in a new session with no conversation, so the two files must hold everything the build needs.

## Steps

1. **Folder.** `mkdir -p plans/<task>`. If `plans/<task>/spec.md` exists with `Status: draft`, read it and `llm.md`, and carry on from `questions.md`, then the `## Open` section of `llm.md`, without asking again about anything it settles. If `questions.md` holds a round that the two files do not record, link it and wait for `done`. Do not overwrite it.

2. **Get the task.** If the user typed it with the command, use that and do not ask. Otherwise ask in the chat, never in `questions.md`. Ask the user to describe it, and search nothing and read no code before they answer. Every point their answer leaves open goes in `questions.md` (step 3); never settle one silently. Before the first round, write `spec.md` with `Status: draft`, and `llm.md` with the task under `## Goal`.

3. **Interview.** First read the test skills listed in step 5. Then invoke the `grilling` skill and follow it until its frontier is empty, finding facts yourself and putting only decisions to the user. The tree must settle:
   - the behaviour, item by item,
   - what is out of scope,
   - the seams each item is tested at (the `tdd` skill: test only at agreed seams),
   - the one command that proves each item done, or, for a visual item, the story the user approves it in.

   Ask about a seam only when the test skills leave it open.

   Put each round in `plans/<task>/questions.md`, never in the chat. This replaces the `grilling` rules on round format, when a decision is settled, and asking only decisions. Overwrite the file each round, in the format below:
   - **Context** comes first, under the title: two or three plain sentences on what is being built and what the user needs to know to answer the questions. No file names and no jargon.
   - **Needs you**: a decision goes here only when all three hold: the answer visibly changes what gets built, there are several reasonable answers, and neither the task, the code nor common practice gives a sensible default. At most five for the whole spec, the most important first, each with your recommendation filled in. Never an implementation choice.
   - **Assumed**: every other decision, with the default you took, implementation choices included. One line each, at most 15 words. What the user will see comes first, technical choices last. Never settle a decision without listing it.
   - A question is one line of at most 15 plain words, then its options (`a.`, `b.`), one short line each, then `Assumed answer:` with the option you recommend. No reasons and no background.
   - The chat message is only "Change any answers you want, save, and reply `done`." and the link to the file, as a markdown link to the absolute path.
   - When they reply, read the file. Every answer and every assumption is settled as it is written, including the ones they did not change. One that asks you something goes in the next round. Write another round only for that, or when an answer opens a decision that belongs under **Needs you**.

   Write both files as you go, in the formats below, because the two files are the record of the interview and a new session must be able to resume from them alone:
   - When the user answers a round, put every settled decision in them, in one edit, before you ask the next round.
   - When you verify a fact, add it to `## Facts` in `llm.md` straight away.
   - Keep the questions for later rounds under `## Open`. The round you have asked is in `questions.md`; a resumed session finishes it before anything under `## Open`.

   When a bug fix changes what the user sees, ask whether it needs a story that shows the fixed state. A story is only for the user to look at: it is never an item, has no check and no test, and never stands in for a check a test could make. If they agree, it goes under `## Stories` in `llm.md`. Never ask how a story is tested or checked.

   A visual item is one no test can see without faking the browser, such as layout. It has a `visual:` line naming its story instead of a check, and is visual only when the user agrees no honest test exists. When it cannot be settled in text, build its story and try solutions in it with the user; the picked code stays for `/build` to review.

   If a design screenshot is supplied, go through it element by element before approval; each element that is new, or differs from ours, becomes an item that names it.

4. **Finish both files.** `## Open` in `llm.md` must be empty; delete it. Each item in `llm.md` has exactly one `check:` command or exactly one `visual:` line; an item with neither is not ready, so go back to the interview rather than invent one.

   Put every fact you verified about the code during the interview under `## Facts` in `llm.md`, with the file and line where you found it. Write the fact itself ("`status` in `api/types.ts:42` is `'open' | 'closed'`"), not how to find it, so `/build` does not have to find it again; only verified facts, because a guessed fact is worse than none. Say how each is verified, taking each as far as is cheap:

   1. `file:line`: you read it at that line.
   2. `walked`: you followed the code path and the wrong case cannot happen.
   3. `ran`: you ran code that proves it (a command, a script, or a test), and the output is in `llm.md`.

   A fact that an item's safety depends on must be `ran`.

   For each item, search `@intact/core`, `packages/component-library` and the feature package for a helper, hook, schema or component it can reuse, and record each hit under `## Facts` as `reuse: <symbol> from <package> — <file:line>`, so `/build` uses it by name and writes none of its own. An item with no hit says `reuse: none found in <places searched>`.

5. **Write the acceptance tests.** One test per item with a check, at the agreed seam; a visual item has no test. This is the outer loop that defines done (the red → green loop for each item happens in `/build`). Before you write a test, read `tdd`, `frontend-testing`, `no-tautological-tests` and `code-test-colocation` in `.claude/skills/`. Expected values come from the spec, never from the code.

6. **Review the tests.** First run `git add -N <new test files>` so `git diff` shows them (this commits nothing). Then use the `reviewer` subagent (the Agent tool, `subagent_type: reviewer`): give it the test files, the same test skills, and the uncommitted diff from the branch's merge base (`git diff $(git merge-base origin/<base> HEAD)`). It reviews against the skills only, because it did not write the tests. Add its findings to `plans/<task>/test-review.md`, and keep every finding already there. When there are any, launch the `test-fixer` subagent (the Agent tool, `subagent_type: test-fixer`) in the same response, with the task name, the test files and the test skills: it fixes the tests and deletes the fixed findings. Do not fix a finding yourself, and do not re-read the tests: this conversation is large, and every request re-sends all of it. Then review the fixes in a new round: give the reviewer the findings `test-fixer` left open or rejected, with the reasons, and tell it not to report them again. Repeat until the reviewer reports no Required findings, at most three rounds.

7. **Prove they fail.** Run `.claude/skills/build/spec-check.sh plans/<task>/spec.md`. Every item with a check must report `FAIL` for the right reason (the behaviour is missing, not a typo or a missing import); a check that passes now proves nothing, so fix it. A visual item reports `VISUAL`. When no item has a test, skip steps 6 and 7's test work and link no test files or `test-review.md` in step 8.

8. **Stop for approval.** Commit nothing, before or after approval. Any text you write comes first, then the line "Reply `approved` to approve the spec, or say what to change.", then the links to `spec.md`, each test file and `test-review.md`, one per line. Write each link as a markdown link to the absolute path, `[name](file:///absolute/path)`; a relative link does not open in the terminal. The links are the last thing in the message; write nothing after them. When they approve, change `Status: draft` to `Status: approved` and tell them to start a new session on this branch with `/build`. If they want changes, make them and repeat from step 6.

## spec.md format

The user reads only this file. Each item is one short line of what the user will see, with no file names, reasons or detail.

```markdown
# <task>

Status: draft

- [ ] 1. Starring a group card stays on the page.
- [ ] 2. ...
```

## questions.md format

```markdown
# Delete a group

A new button on the group page that deletes the group.
A group can have members, and a member can be in more than one group.

## Needs you

1. What happens to the members when a group is deleted?
   a. They stay
   b. They are deleted too
   Assumed answer: a

2. ...

## Assumed

- Confirm button: "Delete group"
- After deleting: back to the group list
- Data: the existing groups endpoint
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

## Open

- <A decision not yet put to the user.>
```

Item numbers in `llm.md` match `spec.md`. Omit `## Stories` when the user asked for no story. Every story a `visual:` line names is listed under `## Stories`.

A check is one shell command run from the repo root, for example `pnpm --filter @app/frontend exec vitest run src/pages/Results/Results.test.tsx`, kept to the one test file so it is fast.

`/build` ticks items in `spec.md` (`[x]`) and may mark one blocked (`[!]` with a `blocked:` line under it) when the check or test itself is wrong. Nothing else changes after approval.
