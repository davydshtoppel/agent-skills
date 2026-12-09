# Agent skills

Skills for Claude Code and GitHub Copilot (and other harnesses that read `~/.agents/skills`). One folder per skill under `skills/`, installed with [`npx skills`](https://github.com/vercel-labs/skills).

## Contents

- **skills/explain-diff/** - `/explain-diff <feature-branch> [base-branch]`: analyzes the changes between two branches with plain git (overview, Mermaid diagrams, design/performance/concurrency/tests/clean-code analysis, verdict)
- **skills/explain-pull-request/** - `/explain-pull-request <pr-number> [base-branch]`: fetches a PR/MR by number (GitHub/Gitea, Bitbucket Server, GitLab; no `gh` CLI) and runs `explain-diff` on it
- **skills/create-junit-test/** - `/create-junit-test`: writes, refactors and maintains JUnit 5 + AssertJ + Mockito tests
- **skills/interview/** - `/interview` ("interview me"): asks you about open decisions before a spec, issue or implementation
- **skills/spec/** - `/spec`: writes or updates a spec (goal, scope, non-goals, Given/When/Then acceptance criteria, open questions)
- **skills/breakdown/** - `/breakdown`: breaks a spec, story or issue into self-contained tasks (vertical slices, at most 5 ACs each, one implementation run each), written as tracker subtasks, a file or in the conversation
- **skills/test-driven-development/** - `/test-driven-development`, also loaded on its own when the agent fixes a bug, changes behavior or implements a spec, plan or one task of a task list: red → green → refactor, one behavior (or AC) per cycle; a bug fix starts with a failing reproduction test
- **skills/atelier/** - `/atelier`: explore → your decisions → plan → implement → review with two approval checkpoints. `SKILL.md` (orchestrator + planner), subagent prompts `explorer.md`, `implementer.md`, `reviewer.md`, `models.md` (model names and setup fixes per platform), and `scripts/atelier` (bash 3.2 compatible bookkeeping script)
- **tests/atelier.test.sh** - smoke test for `scripts/atelier` (`/bin/bash tests/atelier.test.sh`)

## Installation

```bash
npx skills add davydshtoppel/agent-skills -g              # all skills, pick agents when asked
npx skills add davydshtoppel/agent-skills -g -s atelier   # one skill
npx skills update -g                                      # pull new versions
npx skills remove -g <skill>                              # remove
```

`-g` installs each skill once to `~/.agents/skills/<name>` (read by Copilot) and links `~/.claude/skills/<name>` to it for Claude Code.

To work on the skills, link a skill folder of a local clone so your edits are live: `ln -sfn ~/Projects/agent-skills/skills/<name> ~/.agents/skills/<name>` (Claude Code reads it through the `~/.claude/skills/<name>` link that `npx skills` made). `npx skills add ~/Projects/agent-skills -g` copies the files, so edits after it are not seen.

`explain-pull-request` calls `explain-diff`: install both.

### Moving from the dotfiles stow packages

These skills used to be the `skill-*` stow packages of [davydshtoppel/dotfiles](https://github.com/davydshtoppel/dotfiles). On a machine stowed with them, remove the links first, then install with npx:

```bash
cd /path/to/dotfiles   # a checkout that still has the skill-* packages
stow --no-folding -t ~ -D skill-explain-diff skill-explain-pull-request skill-create-junit-test skill-interview skill-spec skill-atelier
npx skills add davydshtoppel/agent-skills -g
```

If the dotfiles checkout no longer has the packages, delete the dangling links by hand: `find ~/.claude/skills ~/.agents/skills -maxdepth 3 -type l ! -exec test -e {} \; -print -delete`, then remove empty skill folders and install.

## Spec-driven workflow

The `interview`, `spec`, `breakdown` and `test-driven-development` skills are small. `spec` and `breakdown` start `interview` themselves when decisions are open; otherwise you chain the skills in the prompt. The files (or tracker items) carry the state, so each step can start in a new session.

| Step | Prompt | Result | You decide |
|---|---|---|---|
| 1. Spec | "write the spec for X in spec.md" (asks first when decisions are open) | `spec.md`: what to build, ACs in Given / When / Then | Scope, behavior, ACs |
| 2. Breakdown | "break down spec.md into tasks in tasks.md" (asks first when decisions are open) | `tasks.md`: vertical slices, at most 5 ACs each, with seam, likely files, shared decisions, dependencies; a `## Decisions` section for the whole list | Slices, seams, order, technical choices shared by tasks |
| 3. Review | Read `tasks.md`: Assumptions, Open questions, `blocked` tasks | Answers go into the spec. Rerun step 2. | Whether the tasks are right |
| 4. Implement | New session per task: "implement T1 of tasks.md" | Tests and code for T1, T1 set to `done`, next ready task named | Each task's diff |
| 5. Change | "update spec.md: …", then rerun step 2 | `done` tasks stay; the other tasks are made again; changed ACs of `done` tasks get new tasks | The changed decisions |

- `spec` and `breakdown` ask only open decisions in their scope that the request touches and that were not asked in this session yet; an update does not ask the old open questions again unless you ask for it. Say "no questions" to skip the interview: they then put guesses under Assumptions and gaps under Open questions. They also skip it in a subagent.
- A technical choice that only one task needs is not asked in step 2. Say "interview me, then implement T3 of tasks.md" to settle it at the start of that run.
- A small spec (5 ACs or fewer) needs no breakdown: "implement spec.md". A bigger one makes `test-driven-development` stop and ask for a split.
- With a tracker (when a tool for it exists), name the item instead of a file: "break down ABC-123 into subtasks", then "implement T2 of ABC-123". Every tracker write is shown first and waits for your yes.
- One session per task keeps the context small. That is the reason for the 5-AC limit.

## Usage notes

- **interview:** Say "interview me" together with your task (for example "interview me, then write the Jira issue for X"). The skill asks first, then continues your task; the other skill or the request defines the output format. Without a follow-up task, the confirmed list of decisions is the result. `spec` and `breakdown` start it themselves with their own scope. Questions come as plain text (numbered, options lettered, "yes" accepts the recommendations); you can answer only some (`1 yes, 2b`) or ask back (`3: what does X mean?`), and the question is asked again after the answer
- **spec:** Say "write the spec for X" or run `/spec <task>`. It writes the spec from the conversation, a note, an issue or an existing spec. When decisions are open, it starts the `interview` skill first, scoped to behavior (no implementation); say "no questions" to skip it, and missing decisions go to Open questions. Implementation decisions from the conversation are shown after the spec in the conversation, never written to the spec. Name a target (file path, Jira) in the request, or it shows the spec and offers to save it
- **breakdown:** Say "break down spec.md into tasks" or run `/breakdown <spec> [target]`. Use it when a spec is too big for one implementation run. Each task is one vertical slice through one seam with at most 5 ACs, copied in full, plus the seam, likely files, shared decisions and dependencies, so a task can be read alone. When the slicing or a technical choice shared by two or more tasks is open, it starts the `interview` skill first; a choice for one task waits for that task's run. Shared decisions go to a `## Decisions` section (in a tracker: the parent item), which a rerun keeps; a changed decision that a `done` task uses gets a new task. Say "no questions" to skip it: gaps go to Open questions and the task becomes `blocked`. Rerun it after a spec change: `done` tasks stay, the other tasks are made again from the spec, and a changed or removed AC of a `done` task gets a new task. Name a target in the request (a file path, or a tracker such as Jira when a tool for it exists: it shows the tasks, asks, then creates one subtask per task under the parent item, or updates the existing ones on a rerun; open questions go to the parent item), or it shows the tasks and offers to save them. Then implement one task per session: "implement T1 of tasks.md"
- **test-driven-development:** Model-invoked: the description makes the agent load it for every bug fix, behavior change, or implementation of a spec, plan or issue, so you need not name it. With a spec, it runs one cycle per acceptance criterion and maps AC to test at the end. A spec with more than 5 ACs makes it stop and ask for a split into tasks first; a whole task list makes it ask which task and recommend the first `todo` task whose dependencies are done (say "all of it" to override). With one task of a task list, it reads only that task (plus the other tasks' titles, statuses and dependencies), asks first if the task is blocked or a dependency is not done, sets it to done only when every AC has a passing test (in a tracker after your yes), and names the next ready task. It skips docs, config and spike code, and says so in one line when a project has no test setup. For dependable loading, add one line to your global CLAUDE.md / Copilot instructions: "For bug fixes and behavior changes, use the test-driven-development skill." It asks you only when the seam (the public interface to test) is unclear, a bug reproduction test does not fail, an acceptance criterion is unclear, or it thinks an existing test is wrong. A calling workflow (plan, orchestrator) wins on scope, order, verification and reporting. Its final reply lists the new tests and confirms each one failed first.
- **atelier:** Entry point is the `atelier` skill on both platforms: `/atelier <task>`, or any message that says "atelier" (for example `atelier: <task>`). Other skills can start it too (for example a git-workflow skill: ticket → branch → atelier → PR). Interactive only. Flow: explore (light model) → your decisions (asked by the main session) → plan (main session on Opus, plus a cheap plan gate) → **checkpoint 1** → baseline verify → implement (mid) → gates (scope, planned tests present, no weakened tests) → verify (+ lint) → review (strong, diff only, once; after a review fix, one focused recheck of the fix diff) → **checkpoint 2** → full suite on accept (or abort and discard the changes). The main session plans, so the skill pins `model: opus`; it warns in one line if the session does not run on an Opus-class model. Subagents are general-purpose subagents that read their prompt file from the skill folder; the orchestrator sets the model on each start: explorer `haiku` / `gpt-6-luna`, implementer `sonnet` / `claude-sonnet-5.5`, reviewer `opus` / `claude-opus-5.5` (Claude Code / Copilot; edit `skills/atelier/models.md` for your subscription or platform). A preflight stops the run if no subagent tool exists (VS Code needs the `agent` tool), and a subagent file without a `usage.md` row is rejected. All deterministic bookkeeping (`state.md`/`usage.md` writes, handoff validation, plan gate, gates, verify/lint runs with a 570 s time limit and a full-suite run with a 3600 s limit (Claude Code runs it in the background), snapshot and review diffs, baseline comparison, usage report) is done by the script `scripts/atelier` in the skill folder, so the orchestrator only routes on its exit codes. The orchestrator calls it by absolute path; no `PATH` setup is needed. The preflight stops the run if the script is missing. To be interviewed before explore, say "interview me, atelier: <task>": the `interview` skill asks first and then starts the atelier, which does not ask the settled decisions again. The skill has no `allowed-tools` (the platforms use different tool names). To avoid a permission prompt on every script call in Claude Code, add to `permissions.allow` in `~/.claude/settings.json`: `Bash(~/.claude/skills/atelier/scripts/atelier *)` and the same rule with your absolute home path (`Bash(/Users/<you>/.claude/skills/atelier/scripts/atelier *)`), `Bash(git --no-pager status *)`, `Bash(git --no-pager rev-parse *)`, `Bash(git --no-pager diff *)`, `Edit(.atelier/**)`. A usage ledger (`usage.md`: one row per subagent start and per verify/lint/full-suite run) is summarized at the end of a run: per-agent totals, retry/deviation/fix counts, command results. Tokens are approximate; on Copilot only model and measured duration are logged (tokens via `/usage`). Runs are stored in `<project>/.atelier/runs/<id>/` (added to `.git/info/exclude`) and can be continued with `resume <id>`. No per-project config: the verify command is auto-detected each run. The atelier knows nothing about tickets, branches, commits or PRs: it leaves the changes uncommitted in the worktree, so combine it with your own skills (for example a git-workflow skill that creates the branch and commits).
