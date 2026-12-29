# Token results

Repo: match-predictor. Runs 1 to 3 start from commit `d642b5e`. Run 4 starts from `b2bd7f8`, which adds Knip scripts and dependencies. Model: Opus 5.6, with Sonnet 5.6 for the reviewer agents. Figures are from `/cost`.

Task, the same each time: "Add an /accuracy page with a chart comparing how many results the ML model and the Poisson model got right each matchweek this season."

## Totals

| Run | Date | Branch | `/spec` | `/build` | Total |
|---|---|---|---|---|---|
| 1. Plain prompt | 22 Dec 2026 | `cost` | - | - | $1.46 |
| 2. Original `/spec` and `/build` | 22 Dec 2026 | `cost-spec` | $3.33 | $2.15 | $5.48 |
| 3. New questions and Serena | 23 Dec 2026 | `cost-serena` | $2.31 | not recorded | - |
| 4. test-fixer agent and Serena | 25 Dec 2026 | `cost-fixer` | in progress | - | - |

## Tokens

| Run | Model | Input | Output | Cache read | Cache write | Cost |
|---|---|---|---|---|---|---|
| 1. Prompt | Opus | 565 | 17.3k | 1.3m | 105.6k | $1.46 |
| 2. `/spec` | Opus | 783 | 36.2k | 4.1m | 150.9k | $2.75 |
| 2. `/spec` | Sonnet | 38 | 22.0k | 510.7k | 123.8k | $0.58 |
| 2. `/build` | Opus | 216 | 18.6k | 2.4m | 127.5k | $1.88 |
| 2. `/build` | Sonnet | 14 | 5.0k | 110.5k | 85.4k | $0.27 |
| 3. `/spec` | Opus | 394 | 25.1k | 2.4m | 117.2k | $1.93 |
| 3. `/spec` | Sonnet | 26 | 15.8k | 523.3k | 66.0k | $0.38 |

Haiku was under $0.01 in every run.

## Where the money went in run 2

Worked out from the session logs. It comes to $5.42 of the $5.48.

| | `/spec` | `/build` | Total |
|---|---|---|---|
| Reviews and fixes | $1.21 | $0.65 | $1.86 |
| Reading code and skills | $0.77 | $0.50 | $1.27 |
| Writing the code | - | $0.64 | $0.64 |
| Starting and finishing | $0.28 | $0.34 | $0.62 |
| Writing the spec and tests | $0.57 | - | $0.57 |
| Interview | $0.46 | - | $0.46 |

## What was different in each run

- **Run 1:** the task as one prompt. It asked one question.
- **Run 2:** questions one at a time, 3 rounds of test review, 8 spec items, a new API endpoint.
- **Run 3:** questions in one file, Serena on, claude.ai connectors off, 4 spec items, no new API endpoint.
- **Run 4:** as run 3, with test fixes done by the `test-fixer` agent.

## Limits

- One run of each, so chance plays a part.
- Several things changed between runs 2 and 3, so the saving cannot be put down to any one of them.
