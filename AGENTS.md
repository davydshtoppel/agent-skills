# AGENTS.md

This file provides guidance to coding agents (Claude Code, GitHub Copilot, and others) when working with code in this repository.

## Overview

Agent skills for Claude Code and GitHub Copilot, installed with `npx skills add davydshtoppel/agent-skills -g` (see `README.md`). Shell, editor and rule files stay in the `dotfiles` repo.

## Layout

- One folder per skill: `skills/<name>/SKILL.md`, plus supporting files in the same folder (implement-task: role prompts and `models.md`). `npx skills` installs each folder to `~/.agents/skills/<name>` and links `~/.claude/skills/<name>` to it.
- One `SKILL.md` serves both platforms. Frontmatter: `name`, `description`, `argument-hint` (implement-task also `model`). No Copilot-only keys (`mode`, `tools`). `allowed-tools` (space-separated string, Claude Code tool names; other platforms ignore it) only on explain-diff and explain-pull-request, to keep their git commands free of permission prompts; the other skills leave it out and ask as usual. Descriptions contain no angle brackets (the Agent Skills spec forbids them). Skill bodies name no platform and no platform tool: they describe the capability ("start the `interview` skill", "if a question tool exists", "the arguments given with the invocation"); the model knows its own tool names. The one exception is a lookup table the skill reads on demand (implement-task `models.md`, exact model names per platform).
- Tests, if a skill gets a script, live in `tests/`, outside `skills/`, so they are not installed.
- Keep a `scripts/` file executable (`git update-index --chmod=+x`).

## Skills

### explain-diff
Contains a user-invoked skill for analyzing code changes between two branches:
- **`skills/explain-diff/SKILL.md`** - `/explain-diff`, one file for Claude Code and Copilot. Takes a feature branch (required) and optional base branch (defaults to current branch). Uses pure git to compute the diff, then produces an overview, a Mermaid diagram of affected components, and a categorized analysis (design, performance, complexity, concurrency, clean code) with a final result verdict. Handles already-merged branches by detecting ancestry and using the merge commit's first parent as the effective base.

All git commands use `git --no-pager` to prevent interactive pager prompts.

### explain-pull-request
Contains a user-invoked skill for analyzing a pull request or merge request by number:
- **`skills/explain-pull-request/SKILL.md`** - `/explain-pull-request`, one file for Claude Code and Copilot. Accepts a PR/MR number and optional base branch. Fetches the PR source branch via remote refs (tries GitHub/Gitea, then Bitbucket Server, then GitLab), resolves the target branch, then starts the `explain-diff` skill — no `gh` CLI required. Fetches use a `+` refspec, so a rerun after a force-push overwrites its own `pr/<N>-explain` branch.

It tries three ref conventions in order: `refs/pull/${N}/head` (GitHub/Gitea/Forgejo), `refs/pull-requests/${N}/from` (Bitbucket Server/Data Center), `refs/merge-requests/${N}/head` (GitLab).

Merged PR handling: ancestry check detects merge-commit merges; `MERGE_COMMIT^1` is used as the effective base. Squash/rebase merges are unaffected (original commits are not ancestors). All fetch commands use `GIT_TERMINAL_PROMPT=0`; `git remote show` uses `-n` (no network access).

### create-junit-test
Contains a user-invoked skill for generating, refactoring, and maintaining Java unit tests following comprehensive conventions. Use when writing new tests, refactoring existing tests, or for test maintenance when the code under test has evolved (constructor changed, API updated, tests broken after refactoring):
- **`skills/create-junit-test/SKILL.md`** - one file for Claude Code (`/create-junit-test`) and GitHub Copilot. The frontmatter has only `name`, `description` and `argument-hint`. No `allowed-tools`: Claude and Copilot use different tool names and formats, so each platform asks for permissions as usual.

The skill enforces:
- **JUnit 5 + AssertJ + Mockito** — detect availability, fall back to JUnit 4 asserts
- **Readability first:** a test reads top to bottom; stubs, the call on `subject` and assertions stay in the test method; duplication between tests is fine. Data objects are built inline with their constructor or existing builder; a helper that wraps one constructor call is an anti-pattern. A `private static a<Type>(...)` data helper is allowed only when building takes several statements and two or more tests need it. No assertion helpers, no stubs in `@BeforeEach`, no Mother/Fixtures/builder classes.
- **Data classes are never mocked:** records, Lombok DTOs, POJOs, generated models, JPA entities, value/domain objects without collaborators are real instances. No `mock(Dto.class)`, `when(dto.getX())`, `RETURNS_DEEP_STUBS`. Only collaborators are mocked; time and randomness use `Clock.fixed(...)` / `new Random(seed)`.
- **Assertions:** one `assertThat` chain per Act result, starting at the root object: `.returns(...)` per field (lambda for nested fields), at most one `.extracting(...)` as the last step, with typed factories (`list(Foo.class)`) and method references. Type narrowing only via `asInstanceOf(type(Foo.class))`, never a cast or `instanceof`. No `assertThat(result.getX())`, no `.satisfies(...)`, no computed expected values.
- **Test organization:** `when<Condition>_then<Expectation>` names, `@DisplayName` on every test method; `@Nested` only for 5+ public methods, never for a single test
- **Mocking:** `@Mock` + `@ExtendWith(MockitoExtension.class)`; no `@InjectMocks`; no `verify()` on stubbed methods (strict stubs handle that)
- **AAA structure:** Arrange / Act / Assert with blank-line separators; inputs in named `var`s; no control flow in tests
- **Parameterization:** inputs that hit the same branch go into one `@ParameterizedTest`
- **Self-check:** each rule section has a BAD → GOOD table; step 5 searches the test for every BAD pattern
- **Run loop:** step 6 runs only the generated test class, fixes and reruns (max 3 runs); it never changes an expected value to match suspected buggy code, never deletes, disables or weakens a test
- **No `mockStatic` / `mockConstruction`:** test with the real static call or `new`

### interview
A keyword-triggered skill ("interview me", `/interview`; no "grill me", which belongs to Matt Pocock's `grilling` skill) that asks the user about open decisions before a task. File: `skills/interview/SKILL.md`. Frontmatter: `name`, `description`, `argument-hint` only.

**Design constraints (keep them when editing):**
- **A phase, not a product.** No output format of its own. If another skill or a template produces the result, it reads that format first (without running it) and makes sure the decisions cover its sections. After the confirm step it continues the task the user asked for and runs that other skill then. It never names other skills, so it composes with skills you do not maintain. With no follow-up task, the confirmed list is the result.
- **Started by spec and breakdown.** The description names these two callers only (not implement-task, which asks no decisions). The signal is the scope: a calling skill gives one; the interview asks only within it and stops after the confirm step, so the caller writes the result (it does not start the caller again). Reason: an interview with no known result drifted into implementation details, which a spec must leave out.
- **No topic checklist.** The model knows what a spec or an implementation needs. The skill says only: ask the decisions the result depends on, and only when the answer changes the result.
- **Question protocol:** facts from context and code, never from the user; a guess is an assumption, not a fact; rounds of questions whose prerequisites are settled; wide-impact questions alone, easy ones together (at most 4); a recommended answer ("yes" accepts it; "yes" alone accepts the whole round only when no question asked back is open; a question back wins over "yes"); a question the user asks back is answered first (code lookup within the task, `file:line`, a guess goes to the assumptions list), then the same question is asked again and the next round waits for it; answers in a partial reply are kept, an unanswered question is asked again or recorded as open; the progress check is "continue / stop", not yes/no; an unanswered question is never taken as the recommendation; "don't know" becomes an open question; progress check every few rounds.
- **Plain text, no question tool.** Numbered questions, lettered options. The question tool renders badly in some clients (IDEA plugin), hides the context above it, and its form makes a question back look like an answer. implement-task uses the question tool for its fixed-option prompts (dirty worktree, accept).
- **Keep it minimal.** STE English, about 30 body lines, no self-check table (it repeated the rules).

### spec
A standalone skill (`/spec`, or a request to write, draft or update a spec) that writes a spec: what to build and how to check it, not how to build it. File: `skills/spec/SKILL.md`. Frontmatter: `name`, `description`, `argument-hint` only.

**Design constraints (keep them when editing):**
- **Starts the interview.** Part of an SDD set of small skills. It names one skill: `interview` (started by name, no file-read fallback). Scope: Goal, Scope, Non-goals and AC behavior, no implementation. It asks only a decision that is in this scope, that the request makes or changes, that neither source nor code answers, and that was not asked in this conversation yet (so the chain "interview me, then write the spec" and a deferred answer do not give a second interview). In update mode the source's open questions are not asked again unless the user asks. It skips the interview when no such decision exists, on "no questions" (not "draft": "draft a spec" is a trigger phrase), in a subagent, or when interview is not installed. Reason: one command, and the interview knows the result from the start, so it does not drift into implementation.
- **Lean format:** Goal, Context, Scope, Non-goals, Acceptance criteria, Assumptions, Open questions. Acceptance criteria are numbered `AC-n` in Given / When / Then.
- **No questions outside the interview.** Missing decisions go to Open questions. A Scope bullet whose behavior is open gets `AC-n: blocked by open question <k>`, never an invented value.
- **No implementation design** (files, classes, steps, tasks): that belongs to a plan. Implementation decisions from the conversation are shown in the conversation only, under "Not in the spec (implementation)", never written to the target, so nothing is lost without the user seeing it and breakdown does not read them as spec facts.
- **Update mode:** keep the source's structure (convert only on request), change only what the request changes, move answered open questions into their section, keep AC numbers stable, list the changed decisions.
- **No fixed target.** The request or the environment names where the spec goes (file, Jira, other tracker). Without a target: show it in the conversation and offer in one line to save or send it.
- **Keep it minimal.** STE English, about 35 non-empty body lines, one example AC, no self-check table.

### breakdown
A standalone skill (`/breakdown`, or a request to break down, split or slice a spec, story or issue into tasks, or to create subtasks) that turns a spec, story or issue with ACs into implementation tasks: the "how" next to the spec's "what". File: `skills/breakdown/SKILL.md`. Frontmatter: `name`, `description`, `argument-hint` only.

**Design constraints (keep them when editing):**
- **Why it exists.** A big spec in one TDD run fills the context (compaction loses done ACs, baseline, seam), and TDD made up the design on the fly. Each task is one TDD run with a fresh context.
- **Task size:** one vertical slice through one seam, at most 5 ACs (one run fits the context), its tests pass without later tasks. A small spec gives one task. Every AC of the spec is in one task; a single AC too big for one run gets its own task plus an open question to split it; dependency order; a step with no behavior goes into the first task that needs it.
- **Self-contained tasks:** title `T<n>`, status `todo`/`blocked`/`done`/`obsolete`, source (link, path or "conversation"), ACs copied in full, seam, likely files, decisions (the shared technical choices the task needs, copied in full from the list's `## Decisions`), dependencies by title. A blocked task copies its question text. No steps, code or class design (the red-green loop finds them).
- **Starts the interview,** like `spec`, with the same ask and skip rules. Scope: slice boundaries, order, seams, and technical choices that two or more tasks depend on; the ACs do not change. A choice only one task needs waits for that task's TDD run: deciding all tasks up front is too much and goes stale once earlier tasks exist, but a shared choice made per run would differ between tasks.
- **No questions outside the interview:** gaps go to Open questions, a dependent task is `blocked`, no invented value. The other question is the yes before a tracker write.
- **No fixed target,** like `spec`: tracker subtasks when the context names a tracker and a tool exists (shown first, created or changed after a yes, because it is outward-facing; tracker statuses map to the four statuses; Assumptions and Open questions go to the parent item); one file with `## T<n>` sections that start with a `Status:` line, then `## Decisions`, `## Assumptions` and `## Open questions`; else the conversation. It never names Jira, and no skill other than `interview`.
- **Update mode** (a rerun after a spec change): `done` tasks stay as they are, and an AC that changed or was removed there gets a new task; all other tasks are made again from the current spec (same behavior keeps its number, an answered `blocked` task becomes `todo`, a task with no behavior left becomes `obsolete` and leaves every Depends on). `## Decisions` (in a tracker: the parent item) is the source of truth for shared decisions, because the spec holds none: a rerun keeps it as settled unless the request changes it, and a changed decision that a `done` task uses gets a new task, like a changed AC. With a tracker, existing subtasks are changed in place by `T<n>` (no duplicates). It lists the changed tasks. This replaced per-case update rules, which three review rounds kept finding gaps in.
- **Name:** not "plan" (clashes with plan mode), and not "spec-breakdown" (shorter; the description names specs, stories and issues).
- **Backlog:** multi-task runs. `implement-task` runs one task per invocation.
- **Keep it minimal.** STE English, about 40 non-empty body lines, no self-check table.

### test-driven-development
A model-invoked skill (`/test-driven-development`, or any bug fix, feature, behavior change, or implementation of a spec, plan, issue or acceptance criteria) for test-driven development. File: `skills/test-driven-development/SKILL.md`. Frontmatter: `name`, `description`, `argument-hint` only.

**Design constraints (keep them when editing):**
- **Auto-load.** The description is pushy ("even if the user does not mention tests"): Claude tends to skip skills for tasks that look easy. It names specs, plans and issues, because "implement plan.md" does not read as a bug fix or feature. It excludes only docs, config and spike code. "Has tests" is not in the description (not known at trigger time); the body's When table handles it.
- **Agent-focused.** The value is a check the agent cannot argue with: red must fail on an assertion that names the missing behavior (a compile, import or setup error is not red; a compile-only stub that throws not-implemented is allowed first, and its error counts as red); a bug reproduction test that passes does not reproduce the bug; never change an expected value, skip, disable or delete a test to get green (exception: the requested change makes the test wrong, then name it); red and green are judged against the noted baseline of failures; the final reply lists the new tests (AC to test with a spec) and confirms each one failed first.
- **Size guard and tasks.** A spec with more than 5 ACs stops before the first test and asks for a split into tasks (it does not name `breakdown`); a whole task list makes it ask which task and recommend the first `todo` task whose dependencies are all `done`. The guard never applies to one task of a task list (a single large AC can make a task bigger). Issues are not guarded (a normal issue must not stop an auto-loaded run). The guard counts ACs only: the seam is picked later. The user can override. One task of a task list: its Decisions are settled; of the task list read only that task (of the others only title, status, dependencies; code and test reading is not limited); a blocked task or an undone dependency needs a yes; set it to done (the file's `Status:` line, or the tracker done status after a yes) only when every AC has a passing test, else name the missing ACs (breakdown never changes a done task, so a skipped AC would be lost); name the next ready task.
- **Specs and plans.** One cycle per AC in dependency order, never all tests first; expected values from the AC; an unclear AC gets no invented value; a plan's test list is the minimum, extra tests are listed; steps with no behavior get no cycle.
- **Differs from Matt Pocock's `tdd`:** no up-front seam confirmation with the user (it would interrupt every auto-loaded change). The agent asks only when the seam is unclear, a reproduction test does not fail, an AC is unclear, or it thinks an existing test is wrong; a new interface alone is no reason to ask; refactor stays in the loop, limited to the code of the change. Taken from it: test at the public seam, no tautological expected values, mock only system boundaries, vertical slices.
- **Callers win.** A calling workflow (plan, orchestrator, role prompt, for example the implement-task implementer) wins on scope, order, verification and how to report; a subagent that cannot ask reports instead; a reproduction test is never rewritten to force red.
- **Project conventions win.** Mocking follows the project test conventions (for example create-junit-test mocks collaborators); only without a convention does it fall back to real objects and boundary mocks. It never names other skills.
- **Keep it minimal.** STE English, about 35 non-empty body lines, no self-check table.

### implement-task
Replaces the former `atelier` (explore → plan → implement → review). Spec, breakdown and interview now settle the "what" and the shared decisions, and the TDD red-green loop finds the design, so the explore and plan phases are gone. Runs one task through an implementer subagent (TDD), orchestrator verify, one review, one fix, one recheck and one checkpoint.
- **`skills/implement-task/`** - one folder for Claude Code and Copilot.
  - **`SKILL.md`** - `/implement-task [task]` orchestrator in the main session. Frontmatter: `name`, `description`, `argument-hint`, `model: opus` (it warns in one line if the session is not on an Opus-class model). The description limits the trigger to `/implement-task`, the name "implement-task", or a calling skill: one run starts two or three subagents. Without it, "implement T3" loads `test-driven-development` in the main session.
  - **`implementer.md`**, **`reviewer.md`** - subagent prompts. The orchestrator starts a general-purpose subagent with "read `<skill dir>/<role>.md` and follow it" and sets the model from **`models.md`** (implementer `sonnet` / `claude-sonnet-5.5`, reviewer `opus` / `claude-opus-5.5` for Claude Code / Copilot, plus a tier row; also the fix for a missing subagent tool). The orchestrator never reads the role files.

**Design constraints (keep them when editing):**
- **One task per invocation.** Input: one task of a task list (`## T<n>` file section or tracker subtask), or a spec or issue with at most 5 ACs. A spec or issue with more than 5 ACs stops (split first); text with no ACs stops (write a spec first). A whole task list makes it ask which task (recommend the first ready `todo` task). A `blocked`, `done` or `obsolete` task, or an undone dependency, needs a yes.
- **No files, no script.** Nothing is written to disk except project code and the task status: no run dir, state, resume, usage ledger, gates or baseline compare. Handoffs are the subagents' fixed-form replies. After a crash the user starts the task again. The former `scripts/atelier` and its test were deleted on purpose.
- **No checkpoint before implementation.** The task was approved during breakdown. The final checkpoint is the only one.
- **Implementer runs TDD.** It starts `test-driven-development`; its prompt is the calling workflow: it never changes the task status, never asks (an unclear AC, wrong decision or missing dependency goes to `not done`), never starts the next task. The user's yes to a blocked task or an undone dependency goes to it as `override`, because TDD checks those again. It reports test, lint and suite commands, baseline failures (test names), AC to test (red seen), changed paths, not done. Every implementer start, also a fresh `fix`, gets the task reference, dirty paths, override, commands, baseline and the paths changed so far. No deviation handling in the orchestrator: whatever is not done is shown at the checkpoint.
- **The orchestrator verifies.** It runs the first reported test and lint commands itself after the implementer and after every fix: output in a shell variable, then the failure lines (grep, max 40) of the whole output, a 20-line tail and the real exit code (a plain `| tail` hides the exit code and failures outside the tail). A failure counts as old only if its test name is in the baseline. A failure goes back to the implementer as `fix`; after 2 fixes that do not pass, it goes to the checkpoint. The fix count resets each time verify starts. No test command: verify is `not run`.
- **Suite.** Before the checkpoint it runs the implementer's module suite command once, if it differs from the test command. A failure is not fixed: it goes to the checkpoint. Reason: the narrow area command misses breaks in other packages.
- **Review loop.** One full review (reviewer reads `git diff HEAD` plus untracked files; in a dirty path only the lines this task needs). On `CHANGES`: one fix with the blocker/major rows, verify, and, if verify passed, one recheck on every path a fix changed since the review (verify fixes included). Open and new rows go to the checkpoint; no second fix.
- **Continue, don't respawn.** A `fix` goes to the last implementer if a send-message tool exists (loaded at the preflight when deferred), else a fresh one.
- **Dirty worktree.** No question and no protection: the skill never commits, so after an accepted task its files and the task-list file are dirty when the next task starts, and the next task usually changes them. The orchestrator keeps the dirty paths in its context; the implementer may change them (never undo their earlier changes), the reviewer and the checkpoint show them apart. Accept says: commit before the next task, so its review shows only its own change.
- **Checkpoint.** Show, then ask. The summary shows the task's paths and `diff --stat` limited to them, the dirty paths apart, verify and suite results, AC to test (flags no passing test and `red seen: no`), review, not done, and the status change Accept makes (so the accept is a shown yes for a tracker write). Options: Accept / Request changes (then ask for notes: implementer fix, verify, no review, checkpoint again). No abort/discard: the user discards changes. A tracker task with no tracker tool makes it ask for the task text or a file.
- **Accept.** Sets the task to `done` (file `Status:` line, or tracker status: the accept is the yes) only if every AC has a passing test and the last verify passed; else it names the missing ACs. Changes stay uncommitted. It names the next ready task and returns control to a calling skill. It never branches, commits or pushes.
- **Project and user rules** are mandatory for the implementer; the reviewer checks them (must/never violation is `major`).
- **Style.** STE English. Platform spots are "if <tool> exists" rules. Model names only in `models.md`.

## Repository Conventions

- When adding or changing a skill, update `README.md` (contents, usage notes) and this file.
- Simplified technical English (STE) in skill files: one instruction per sentence, one word per concept, tables over prose.
- Test a change locally before pushing: `ln -sfn ~/Projects/agent-skills/skills/<name> ~/.agents/skills/<name>` (`npx skills add <local path>` copies, so later edits are not seen). Validate the frontmatter with skill-creator's `quick_validate.py` (it rejects `argument-hint` and `model`, which Claude Code supports: ignore those two).
