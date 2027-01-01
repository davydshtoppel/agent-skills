# Agent skills

Skills for Claude Code and GitHub Copilot (and other harnesses that read `~/.agents/skills`). One folder per skill under `skills/`, installed with [`npx skills`](https://github.com/vercel-labs/skills).

## Contents

- **skills/explain-diff/** - `/explain-diff <feature-branch> [base-branch]`: analyzes the changes between two branches with plain git (overview, Mermaid diagrams, design/performance/concurrency/tests/controversial-points/clean-code analysis, verdict)
- **skills/explain-pull-request/** - `/explain-pull-request <pr-number> [base-branch]`: fetches a PR/MR by number (GitHub/Gitea, Bitbucket Server, GitLab; no `gh` CLI) and runs `explain-diff` on it
- **skills/create-junit-test/** - `/create-junit-test`: writes, refactors and maintains JUnit 5 + AssertJ + Mockito tests
- **skills/interview/** - `/interview` ("interview me"): asks you about open decisions before a spec, issue or implementation
- **skills/spec/** - `/spec`: writes or updates a spec (goal, scope, non-goals, Given/When/Then acceptance criteria, open questions)
- **skills/breakdown/** - `/breakdown`: breaks a spec, story or issue into self-contained tasks (vertical slices, at most 5 ACs each, one implementation run each), written as tracker subtasks, a file or in the conversation
- **skills/test-driven-development/** - `/test-driven-development`, also loaded on its own when the agent fixes a bug, changes behavior or implements a spec, plan or one task of a task list: red → green → refactor, one behavior (or AC) per cycle; a bug fix starts with a failing reproduction test
- **skills/implement-task/** - `/implement-task`: implements one task with an implementer subagent (test-driven development), verifies the tests itself, runs one review → fix → recheck with a strong reviewer subagent, and asks you to accept. `SKILL.md` (orchestrator), subagent prompts `implementer.md`, `reviewer.md`, and `models.md` (model names and setup fixes per platform)

## Installation

```bash
npx skills add davydshtoppel/agent-skills -g              # all skills, pick agents when asked
npx skills add davydshtoppel/agent-skills -g -s implement-task   # one skill
npx skills update -g                                      # pull new versions
npx skills remove -g <skill>                              # remove
```

`-g` installs each skill once to `~/.agents/skills/<name>` (read by Copilot) and links `~/.claude/skills/<name>` to it for Claude Code.

To work on the skills, link a skill folder of a local clone so your edits are live: `ln -sfn ~/Projects/agent-skills/skills/<name> ~/.agents/skills/<name>` (Claude Code reads it through the `~/.claude/skills/<name>` link that `npx skills` made). `npx skills add ~/Projects/agent-skills -g` copies the files, so edits after it are not seen.

`explain-pull-request` calls `explain-diff`: install both. `implement-task` uses `test-driven-development`: install both.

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
| 4. Implement | New session per task: "implement T1 of tasks.md" (TDD in the session), or `/implement-task T1 of tasks.md` (TDD in a subagent, plus verify and review) | Tests and code for T1, T1 set to `done`, next ready task named | Each task's diff |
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
- **implement-task:** Run `/implement-task T3 of tasks.md` (or a tracker subtask, or a spec or issue with at most 5 ACs), or say "implement-task". Other skills can start it too (for example a git-workflow skill: ticket → branch → implement-task → PR). Interactive only. Flow: an implementer subagent (`sonnet` / `claude-sonnet-5.5`) runs `test-driven-development` for the task → the main session runs the reported test and lint commands itself (failures go back for a fix, at most 2 in a row) → a reviewer subagent (`opus` / `claude-opus-5.5`) reviews the diff once; on findings, one fix, verify and one recheck of the fix → the module suite once → **checkpoint**: Accept or Request changes. On accept it sets the task to `done` (only if every AC has a passing test), leaves the changes uncommitted and names the next ready task. Commit before the next task, so its review shows only its own change (uncommitted files are not blocked, only shown apart). No files are written besides your code and the task status, so there is no resume: after a crash, start the task again. It never branches, commits or pushes. It needs a subagent tool (VS Code needs the `agent` tool); edit `skills/implement-task/models.md` for other models. Requires `test-driven-development`. It replaces the former `atelier` skill: remove an old install with `npx skills remove -g atelier`.
