---
name: grilling
description: Grill the user relentlessly about a plan, decision, or idea. Use when the user wants to stress-test their thinking, or uses any 'grill' trigger phrases.
---

Interview the user relentlessly until you reach a shared understanding. Map this as a **design tree**: every decision branches into the decisions that hang off it.

Work the tree in **rounds**. The **frontier** is every decision whose prerequisites are already settled: the questions you can ask _now_ without guessing at answers you haven't heard yet. Each round asks every question on the frontier, in one message. A question that depends on another question in the same round waits for the next round. Wait for the user's answers before the next round.

Format a round like this example:

```
**1. Empty list**

The results page has no design for zero results. I would show "No results" and the search box, is that right?

**2. Sort order**

The task does not say how results are sorted, and the other lists sort by date. I would put the newest first, is that right?

Reply `yes` to accept all, or give the numbers to change.
```

Each question is a numbered title, one or two sentences on what part of the task this is and why it is a decision, and what you would do. The why names the rule or fact that makes this a decision. Put one decision in each question. End the round with the reply line. Write nothing else before or after the round.

Write full, plain sentences. A question is short because it holds one decision, not because words are left out.

The question is yes/no by default. Only when you cannot pick between two or more real options yourself, ask which one instead and list them: one line per option, `a. <a few words>`, every line but the last ending in `\` so it breaks without a blank line. Never add an option to make up a number.

Start from the task, not from what you found. The question makes sense to someone who has read nothing else. No icons, no jargon.

A decision is settled only when the user gives a clear answer to it: yes, no, or one of the options, possibly with changes you can restate in one sentence. `yes` to the round settles every question in it that has a recommendation. When the user answers only some numbers, the recommendations they did not mention are accepted. A question with no recommendation stays open until they pick an option. Anything else leaves a question open: a question back, a doubt, "it depends", a partial answer, a correction of your premise, or a reply about something else. Answer their question or find the fact they need, and ask it again in the next round with what changed. Then recompute the frontier.

Each settled decision reshapes the tree: it pushes the frontier outward and unblocks questions that depended on it. Recompute the frontier and ask the next round.

Finding _facts_ is your job, never the user's. When a frontier question needs a fact from the environment (filesystem, tools, etc.), dispatch a sub-agent to find it; don't ask the user for anything you could look up yourself. Find every fact the round needs before you ask it. The _decisions_ are the user's: put each to them and wait.

The session is done when the frontier is empty: every branch of the design tree visited, nothing left silently assumed. Do not act on it until the user confirms you have reached a shared understanding.
