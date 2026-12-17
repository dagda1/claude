---
name: spec-from-use-case
description: Turn the use case written on this branch into a spec and failing acceptance tests, ready for /build. There is no interview — the use case is the source.
disable-model-invocation: true
---

# Spec from use case

The task is the current branch (`git branch --show-current`). It is also the folder name. If it is the base branch, stop and say so. The base branch is the remote's default branch: `git symbolic-ref --short refs/remotes/origin/HEAD | sed 's|^origin/||'`.

This skill does the job of `/spec` with a use case in place of the interview. It writes the same things: `plans/<task>/spec.md`, `plans/<task>/llm.md` and the acceptance tests. Read `.claude/skills/spec/SKILL.md` now. Its two file formats and its steps 4 to 8 apply here unchanged. Its steps 2 and 3 do not apply: never ask the user anything the use case settles.

The use case is the source of truth and `/use-case-spec` is the only thing that writes it. Never edit a file under `docs/use_cases/`.

## Steps

1. **Folder.** `mkdir -p plans/<task>`. If `plans/<task>/spec.md` exists with `Status: draft`, read it and `llm.md` and carry on from the first step below that is not done.

2. **Find the use case.** The use cases of the task are the `UC-*.md` files under `docs/use_cases/` that this branch added or changed:

   ```bash
   git diff --name-only $(git merge-base origin/<base> HEAD) -- docs/use_cases
   git ls-files --others --exclude-standard docs/use_cases
   ```

   If there is none, stop and tell the user to write one with `/use-case-spec` first. If there are several, the spec covers all of them.

3. **Check it.** Run the validator on those files:

   ```bash
   python3 .claude/skills/use-case-spec/scripts/validate_use_case.py --strict <files>
   ```

   If it reports anything, stop and show its output. If `docs/open_questions.md` holds a question on one of these use cases that is still open, stop and list them. The user settles both with `/use-case-spec`.

4. **Items.** Read each use case. Each of these becomes exactly one item:
   - the main success scenario, as the goal the actor reaches,
   - each alternative flow,
   - each business rule that no other item's test already proves.

   Add an item for a single step of the main success scenario only when the user sees its result and the goal item's test does not prove it.

   Preconditions are test setup, never items. Postconditions are what the tests assert: the success postconditions in the goal item, the failure postconditions in every alternative-flow item that ends the use case.

   In `spec.md` an item is one short line, worded as the use case words it. In `llm.md` each item gets a `source:` line before its check, naming every part of the use case it proves:

   ```markdown
   - 2. <The detail the build needs.>
     - source: UC-001 A2, UC-001 BR-003
     - check: `<command>`
     - test: `<path>`
   ```

   Then check coverage: every alternative flow and every business rule of the use case is named in some item's `source:` line. One that is named in none is a missing item.

   Add nothing the use case does not say: no extra behaviour, no extra item. `## Out of scope` in `llm.md` says that everything outside these use cases is out of scope, and names the use cases.

5. **Seams and checks.** First read the test skills listed in step 5 of the `spec` skill. Find the facts yourself: where the code lives, the test files that exist, the command that runs one test file. Settle each item's seam from the `tdd` skill and the test skills.

   Ask the user only about a seam the test skills leave open, and about an item you believe is visual: an item is visual only when the user agrees no honest test exists. Put all your questions in one message.

   A step too vague to give a test its expected value is a gap in the use case. Stop and say which step. Do not guess the value.

6. **Finish, test, review, prove, stop.** Follow steps 4 to 8 of the `spec` skill exactly. Expected values come from the use case, never from the code. In the approval message, link each use case file before `spec.md`.
