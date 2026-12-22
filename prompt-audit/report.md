# Prompt audit: ~/claude

## Assumptions

- **Project root and scope:** `/Users/paulcowan/claude`, every prompt file in it. Files outside it were neither read nor searched. `~/.claude/CLAUDE.md` and `~/.claude/rules/` apply to every project and were not audited. Name them in a new request to include them.
- **Target model:** Claude Opus 5.6 for skills, `CLAUDE.md` files and templates. The pinned model for agents: Sonnet for `reviewer` and `grader`, Haiku for `writer`. The `.devin/` files run in Devin, whose model is unknown, so they get only shared-text and stale-fact findings.
- **Git history was not used.** The audit needs git 2.45 or newer and this machine has 2.42.0. Conflicts that need history to settle are flags, not edits.
- `.claude/settings.json` was printed by mistake during the inventory. It holds no secrets, and no finding uses it. The `.devin` config and hook settings were not read.
- .env files, credential files, private keys, and a coding agent's settings and MCP files are outside this audit, so a prompt or model ID kept in one may not have been checked.

## Summary

The main problem is text that the repo has outgrown. Skills point to skill names that do not exist here, and some rules contradict each other. The two flags to read first are F1 (the secret scan uses variables that nothing sets) and F2 (`/branch-review` gives opposite scope rules).

| Group | Proposed edits | Flags |
|---|---|---|
| 1. Dated prompt text | 4 | 0 |
| 2. Brittle skill and config files | 10 | 12 |
| 3. Tool descriptions | not applicable | |
| 4. Request config | not applicable; agent roster check: zero | |

This audit did not run your code or prompts, so it has not measured what any change does on your project. Test each change before you rely on it.

## Proposed edits: high confidence

### 1. Skill references use names that do not exist here
- **Location:** `skills/frontend-api-calls/SKILL.md:90,132`; `skills/frontend-component-structure/SKILL.md:16,20,59,72,76`; `skills/frontend-suspense/SKILL.md:15,52`
- **Evidence:** `react-hooks`, `zod-schemas`, `styling`, `storybook`, `api-calls`, `no-boolean-params`, `bundle-imports`, `react-query`
- **Pattern:** Group 2, volatile specifics
- **Why:** No folder in `skills/` has these names. They match the names in `.devin/skills/branch-review/skill-globs.txt`.
- **Action:** `rewrite` to the names in this repo.

### 2. Three skills have a `name` that differs from their folder
- **Location:** `skills/frontend-component-structure/SKILL.md:2`, `skills/frontend-suspense/SKILL.md:2`, `skills/frontend-prefer-router-links/SKILL.md:2`
- **Evidence:** `name: component-architecture`, `name: suspense`, `name: prefer-router-links`
- **Pattern:** Group 2, contradiction
- **Why:** `README.md:61` sets `name: <category>-<name>`. The other skills and `skill-globs.txt` use the folder name.
- **Action:** `rewrite`.

### 3. Three references point to skills that are not in the repo
- **Location:** `skills/frontend-prefer-rjsf-forms/SKILL.md:94-95`, `skills/tdd/SKILL.md:26`, `skills/diagnosing-bugs/SKILL.md:134`
- **Evidence:** `rjsf-first`, `/codebase-design`, `/improve-codebase-architecture`
- **Pattern:** Group 2, volatile specifics
- **Why:** `skills/` has none of them, and `install.sh` installs only this repo's skills.
- **Action:** `remove` the first; `rewrite` the other two to bring the question to the user. Decline a hunk if you install that skill another way.

### 4. The grader says `/build` uses it
- **Location:** `agents/grader.md:3`, `.devin/agents/grader.md:3`
- **Evidence:** "Used by /build before the review rounds"
- **Pattern:** Group 2, volatile specifics
- **Why:** Neither `build` skill mentions it, and `README.md:24` says `/build` no longer runs it.
- **Action:** `rewrite`. If you never use the grader, delete both files and `README.md:24` instead.

### 5. Finding statuses that no longer exist
- **Location:** `skills/build/SKILL.md:70`, `.devin/skills/build/SKILL.md:71`, `.devin/skills/retro/SKILL.md:30`
- **Evidence:** "and skipped finding"; "or Skipped or Invalid when the user disagrees"
- **Pattern:** Group 2, contradiction
- **Why:** The review rounds allow only fixed, Open and Repeated. A wrong finding is deleted.
- **Action:** `rewrite`.

### 6. A finished task file describes files that are gone
- **Location:** `workflows/Claude outputs/skill-relevance-task.md:1-96`
- **Evidence:** `skills/skills-for-files.sh`, `skills/skills-map.txt`, `workflows/branch-review.md`
- **Pattern:** Group 2, volatile specifics
- **Why:** None of the three paths exists. `skills-for.sh` and `skill-globs.txt` do this job now.
- **Action:** `remove`. **Not in the diff:** your `rm` rule blocked the deletion on my scratch copy, so delete the file yourself.

### 7. The Storybook skill gives a command that `/build` forbids
- **Location:** `skills/frontend-storybook/SKILL.md:172-176`
- **Evidence:** `pnpm --filter <package> storybook`, against `skills/build/SKILL.md:58`: "Never start Storybook"
- **Pattern:** Group 2, contradiction
- **Why:** `/build` loads this skill to write stories. The bare command reads as one to run.
- **Action:** `rewrite` to say the command is for the user.

### 8. Two GOOD examples break the repo's own rules
- **Location:** `skills/frontend-component-structure/SKILL.md:42`, `skills/code-trust-the-types/SKILL.md:21`
- **Evidence:** `}: TeamSummaryProps)`; `r => r.score`
- **Pattern:** Group 2, contradiction; 1c, examples
- **Why:** `frontend-react-typescript:40` requires `Readonly<Props>`. `code-style-defaults:19` bans single-character variables. A model copies an example before it follows a rule.
- **Action:** `rewrite` both examples.

### 9. A flashcard example breaks its own rules
- **Location:** `maths/CLAUDE.md:30`
- **Evidence:** `$|r| < 1$ — the terms must shrink, otherwise the partial sums grow without bound.`
- **Pattern:** Group 2, contradiction; 1c, examples
- **Why:** Line 34 says one fact per card. Line 46 bans em-dashes in prose.
- **Action:** `rewrite` to `$|r| < 1$`.

### 10. `/branch-review` asks for praise that its report format excludes
- **Location:** `skills/branch-review/SKILL.md:171`
- **Evidence:** "Note positive patterns as well as issues"
- **Pattern:** Group 2, contradiction
- **Why:** Lines 101 and 110-112 allow a verdict and open findings only, with no list of what passed. Assumed direction: the detailed format is current.
- **Action:** `remove`.

### 11. Boosters in the bug skill
- **Location:** `skills/diagnosing-bugs/SKILL.md:16`
- **Evidence:** "**Be aggressive. Be creative. Refuse to give up.**"
- **Pattern:** 1a, Boosters
- **Why:** Current models over-apply emphasis like this. Line 49 also tells the model when to stop.
- **Action:** `rewrite` to say what to do when a loop fails. If reasoning then looks shallow, raise the effort setting in Claude Code.

## Proposed edits: medium confidence

### 12. A second read of every Required finding
- **Location:** `skills/branch-review/SKILL.md:95-97`
- **Evidence:** "Reflection pass: re-read each Required finding against the file one final time"
- **Pattern:** 1d, Verification rituals
- **Why:** Opus 5.6 checks its own work unprompted, and `check-quotes.sh` already checks each citation.
- **Action:** `rewrite`. The quality bar stays and the extra pass goes. Re-test on a branch with known false alarms.

### 13. Every fact lookup goes to a sub-agent
- **Location:** `skills/grilling/SKILL.md:30`, `.devin/skills/grilling/SKILL.md:30`
- **Evidence:** "dispatch a sub-agent to find it"
- **Pattern:** 1d, standing delegation mandates; Mis-calibrated sub-agents
- **Why:** Most lookups are one or two file reads. A sub-agent costs more and `/spec` waits for it.
- **Action:** `rewrite` to use a sub-agent only for a wide search.

### 14. Text about what LLMs get wrong
- **Location:** `skills/code-trust-the-types/SKILL.md:101`, `skills/frontend-prefer-router-links/SKILL.md:43-45`
- **Evidence:** "LLMs (and humans under time pressure) reach for `as T`"; "Why LLMs get this wrong"
- **Pattern:** 1a, trait claims
- **Why:** The rule and its reason are already in each file. These lines add only a claim about the model.
- **Action:** `remove`.

## Flags: your decision, not in the diff

### F1. The secret scan uses variables that nothing sets
- **Location:** `skills/review-secret-scanning/SKILL.md:11`
- **Evidence:** `git diff "$MERGE_BASE" "$TARGET" | grep ... || true`
- **Why:** The reviewer receives refs as text in its prompt, not as shell variables. With both empty, git fails and `|| true` returns success, so the scan can look clean. It is a safety check, so I propose no edit.
- **Suggested fix:** Use `<FROM>` and `<TARGET>` placeholders, and say that a git error is a failed scan.

### F2. `/branch-review` gives opposite scope rules
- **Location:** `skills/branch-review/SKILL.md:82-84` against `:100` and `:168`, and `agents/reviewer.md:16`
- **Evidence:** "Code in a changed file counts, including code ... that predates the branch" against "Review the code the diff changed and nothing else"
- **Decide:** Does a finding on an unchanged line count? The Devin copy (`:86-90`) says every finding cites an added line.

### F3. Reviews skip file types that the skills cover
- **Location:** `skills/branch-review/review-prep.sh:35`, `skills/pr-comments/SKILL.md:32`
- **Why:** Only `ts`, `tsx`, `js`, `jsx`, `css` and `json` files are reviewed. The `*.astro` rules in `skill-globs.txt:41-44` never apply in a review. The secret scan rule says "every review, regardless of project type", but a branch with only `.py`, `.yml` or `.sh` changes stops at "No changed files."

### F4. `useQuery` or `useSuspenseQuery` for REST reads
- **Location:** `skills/frontend-api-calls/SKILL.md:15,151` against `skills/frontend-suspense/SKILL.md:15`
- **Why:** Both load when a file imports `@tanstack/react-query`. One says GETs use `useQuery`, the other says data fetching suspends.

### F5. Harbour-only skills load in every project
- **Location:** `skills/frontend-prefer-rjsf-forms/SKILL.md`, `skills/frontend-api-calls/SKILL.md`, `skills/frontend-component-structure/SKILL.md`; triggers in `skill-globs.txt:27,47,54,63`
- **Why:** `install.sh` links all skills into each project. Any project with a `TextField` is told to use `@harbour/form`, and any project with an API folder is told to use `xior` and `alertApi`.
- **Suggested fix:** Move them into the Harbour repo, or start each with "Only when `@harbour/*` is a dependency."

### F6. The AGENTS.md template cites rules the skill does not have
- **Location:** `templates/AGENTS.md:32`; also `:30-36` against `:37`
- **Why:** `frontend-component-structure` has no atomic levels, no `index.ts` ban and no 200-line cap. Line 37 says to list only project-specific rules, but lines 30-36 repeat shared React skills in every new project.
- **Decide:** Add the limits to the skill, or drop line 32.

### F7. File-local components
- **Location:** `skills/frontend-component-structure/SKILL.md:25` against `skills/frontend-no-render-functions/SKILL.md:15`
- **Why:** One allows private child components in the same file. The other gives every component its own file.

### F8. `/implement` overlaps `/build` with different rules
- **Location:** `skills/implement/SKILL.md:27-38`
- **Why:** It runs `tsc` after each item and the full test suite at the end. `skills/build/SKILL.md:58` forbids both. The README does not list it.
- **Decide:** Delete it, or say when to use it.

### F9. The "always-on" skills are not always on
- **Location:** `README.md:32,72`; `skills/assistant-*/SKILL.md:3`
- **Why:** A skill loads only when the model picks it from its description, and `skill-globs.txt:6` excludes these three. Rules that must always apply belong in `AGENTS.md` or `.claude/rules/`.

### F10. Ask before acting on any complaint
- **Location:** `skills/assistant-modification-policy/SKILL.md:11`
- **Evidence:** "When the user complains about something, **ask** if they want it changed before acting."
- **Pattern:** Group 2, Blanket approval requirements
- **Why:** It also stops small, reversible fixes, such as "this test is failing". A narrower form asks only when the complaint names no change.

### F11. Two CDK claims to check against the AWS docs (low confidence)
- **Location:** `skills/cdk-stateful-resources/SKILL.md:26` and `:43,63`
- **Why:** From memory, EFS does not support the `SNAPSHOT` removal policy, and `pointInTimeRecovery` is deprecated in favour of `pointInTimeRecoverySpecification`. I did not check either.

### F12. Devin files name skills that are not in this repo
- **Location:** `.devin/skills/branch-review/skill-globs.txt`, `.devin/skills/build/SKILL.md:17,37`, `.devin/skills/spec/SKILL.md:48`
- **Why:** `testing`, `file-placement`, `storybook`, `rjsf-first` and others may exist on the work machine. Not checked.

## Apply

```bash
cd ~/claude
patch -p1 < prompt-audit/proposed.diff
rm "workflows/Claude outputs/skill-relevance-task.md"
```

Edits 1-5, 7 and 10 rest on what the repo says today, so confirm each one before you apply it. To test edits 11-14, run the same past branch through the skill before and after the change.
