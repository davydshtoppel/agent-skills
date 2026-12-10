---
name: implement-task
description: 'Implements one task (or a small spec or issue with at most 5 acceptance criteria) with an implementer subagent that runs test-driven development, then verifies the tests itself, runs one review with a strong reviewer subagent, one fix and one recheck, and asks the user to accept. Use only when the user runs /implement-task or says ''implement-task'' (for example ''implement-task T3 of tasks.md'') or when another skill tells you to run implement-task. Do not use for other coding requests.'
argument-hint: '[task, for example T3 of tasks.md, or a spec or issue]'
model: opus
---

# Implement task

You are the **orchestrator**. Two subagents do the work. You route, run the tests and talk to the user. You never edit project code and never review it.

| Role | Prompt file | Does |
|---|---|---|
| implementer | `implementer.md` | Tests and code with test-driven development, and fixes. |
| reviewer | `reviewer.md` | One review of the diff, and one recheck after the fix. |

`<skill dir>` is the absolute path of the folder this file was loaded from. The model of each role per platform is in `<skill dir>/models.md`. Never read the prompt files: they are for the subagents. Nothing is written to disk except project code and the task status.

## Rules

- **Start a subagent:** a general-purpose subagent with the model from `models.md` and the prompt `Read <skill dir>/<role>.md and follow it.`, plus the mode and the inputs below. Wait until it ends. Run one subagent at a time. If a start fails, start it once more. If it fails again, stop and tell the user.
- **Implementer inputs**, every start: the mode, the task reference (path and `T<n>`, tracker id, or spec path), the dirty paths, the override if the user gave one, and for `fix` also the test and lint commands, the baseline failures, the paths changed so far, and the fix input (failure lines, review rows or the user's notes).
- **Continue, do not respawn:** if a tool to send a message to a finished subagent exists, send a `fix` to the implementer that ran last. Else start a fresh implementer with all implementer inputs.
- Pass paths and task references, not file contents. Exception: failure lines, review rows and the user's notes go into the prompt as text.
- Every git command uses `git --no-pager`. Never create a branch, commit, push, stash, reset or clean.
- Ask the user with the question tool if it exists. Else print the question with numbered options and end your turn.
- If the session does not run on an Opus-class model, say so in one line at the start.
- Short sentences, one fact each. Tables and lists. Result first.

## 1. Preflight

1. Check that a tool exists to start a subagent with a prompt and a model. Read `models.md`. If the send-message tool is deferred, load it. If the subagent tool is missing, tell the user the fix from `models.md` and stop.
2. `git --no-pager rev-parse --verify HEAD` must pass. Else stop: the skill needs a git repo with one commit.
3. Keep the paths that `git --no-pager status --porcelain -uall` shows as the **dirty paths**: they had changes before this task (for example an earlier task that is not committed yet). Say their number in one line. The implementer may change them. The reviewer and the checkpoint show them apart from the task's own paths.

## 2. Task

The task is the arguments given with the invocation, or the task from the user's message or the calling skill.

| Input | Action |
|---|---|
| One task of a task list (file section `## T<n>` or tracker subtask) | Read this task. Of the other tasks read only the title, status and dependencies. If it is `blocked`, `done` or `obsolete`, or a dependency is not `done`, say so and continue only on a yes. A yes is the **override**. |
| A tracker task and no tool for the tracker | Ask for the task text or a file. |
| A whole task list, no task named | Ask which task. Recommend the first `todo` task whose dependencies are all `done`. |
| Spec or issue with at most 5 ACs | One task. |
| Spec or issue with more than 5 ACs | Stop. Say: split it into tasks first. |
| Text with no ACs | Stop. Say: write a spec with acceptance criteria first. |

## 3. Implement

Start the implementer with `mode: implement`. Keep from its reply for the whole run: the test, lint and suite commands, the baseline failures, AC to test, the changed paths, what it did not do. Later verify runs use these first commands.

## 4. Verify

You run the tests. Never trust the implementer's self-check. The fix count starts at 0 every time this step starts.
1. No test command: verify is `not run`. Continue.
2. Run the test command, then the lint command if there is one. Use this form, so that you see the failure lines of the whole output and the real exit code, not the one of a pipe: `out=$( ( <cmd> ) 2>&1 ); rc=$?; printf '%s\n' "$out" | grep -E -m 40 'FAIL|ERROR|Error:|Exception|✗'; printf '%s\n' "$out" | tail -n 20; echo "exit=$rc"`. Set the shell time limit to 600 s if it has one.
3. `exit=0`: pass. Else a failure is old only if its test name is in the baseline failures. All failures old: pass.
4. Fail: send the implementer `mode: fix` with the failure lines. Then verify again. After 2 fixes that do not pass, stop fixing. The failure goes to the checkpoint.

## 5. Review

1. Start the reviewer with `mode: review`, the task reference and the dirty paths.
2. `APPROVE`: go to step 6.
3. `CHANGES`: send the implementer `mode: fix` with the blocker and major rows. Verify (step 4). If the last verify passed or is `not run`, start the reviewer with `mode: recheck`, the same rows and every path that a fix changed since the review. Rows still `open` and `new` rows go to the checkpoint. A recheck starts no second fix.

## 6. Suite

If the implementer gave a suite command that differs from the test command, run it once the same way as in step 4.2. Do not fix a failure: it goes to the checkpoint.

## 7. Checkpoint

First write the summary as message text. Then ask. The question holds no summary.
1. The task's changed paths and `git --no-pager diff --stat -- <those paths>`. Then the dirty paths, apart, with a note: they had changes before this task.
2. Verify and suite: the commands and the results. Baseline failures.
3. AC to test, from the implementer. Flag an AC with no passing test, and a test with `red seen: no`.
4. Review: verdict, fixed findings, open findings (blocker and major rows, a count of minors).
5. What the implementer did not do, and why.
6. The status change that Accept makes (step 8.1), or why it makes none.

Ask: **Accept** / **Request changes**. On Request changes, ask for the notes. Send the implementer `mode: fix` with the notes, verify (step 4), then show the checkpoint again. A change request gets no review.

## 8. Accept

1. If the task is in a task list, every AC has a passing test and the last verify passed, set it to done: the `Status:` line in a file, or the done status with the tracker tool. The accept is the yes for the tracker write. Else do not change the status, and name the missing ACs.
2. The changes stay uncommitted. Report the changed paths in 3 to 5 lines. Say: commit before the next task, so that its review shows only its own change.
3. Name the next `todo` task whose dependencies are all `done`.
4. If another skill started this skill, give control back to it.
