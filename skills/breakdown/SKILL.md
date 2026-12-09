---
name: breakdown
description: 'Breaks a spec, story or issue with acceptance criteria into small, self-contained implementation tasks (vertical slices), each one implementation run, and asks the open slicing and shared technical decisions first. Use when the user asks to break down, split or slice a spec, story or issue into tasks, to create subtasks for a story or issue, or to update an existing task list after a spec change, or runs /breakdown. Not for writing the spec itself.'
argument-hint: '[spec, story, issue or task list] [target]'
---

# Breakdown

A spec says what to build. A task list says how to build it in slices. One task is one implementation run with a fresh context.

## Input

- The source is a spec, a story or an issue with acceptance criteria (AC), or an existing task list. Read the source and the code that it touches.
- A fact is what the code or the source states. A guess from the code is an assumption.
- Do not change the ACs. A gap or a contradiction in the source goes to Open questions.

## Interview

- Before you write the tasks, start the `interview` skill for the open decisions below. Claude Code: use the Skill tool. Else read `../interview/SKILL.md` and follow it. Give it this scope: slice boundaries, order, seams, and the technical choices that two or more tasks depend on. The ACs do not change. A choice that only one task needs waits for the run of that task.
- Ask only about a decision that is in this scope, that the request makes or changes, that neither the source nor the code answers, and that was not asked in this conversation yet. In update mode, the open questions of the source are not asked again unless the user asks for answers to them.
- Do not start it when no such decision exists, the request says "no questions", you cannot ask the user (for example in a subagent), or the interview skill is not installed. Then missing decisions go to Open questions.

## Tasks

A task is one vertical slice through one seam (the public interface a caller uses). It has at most 5 ACs, so that one run fits in the context. Its tests pass without the later tasks. A small spec gives one task.

| Field | Content |
|---|---|
| Title | `T<n>: <behavior>`, short, in the user's terms. |
| Status | `todo`, `blocked` (copy the open question text), `done` or `obsolete`. In a tracker: its open, blocked, done and closed statuses. |
| Source | The link or path of the spec, or "conversation". |
| Acceptance criteria | Copied in full, with the spec's AC numbers. |
| Seam | The interface that the tests use. |
| Likely files | The components or files that the task will touch. |
| Decisions | The shared decisions that this task needs, copied in full from `## Decisions`, or None. |
| Depends on | Task titles, or None. |

- Every AC of the spec is in one task. A single AC too big for one run gets its own task. Add an open question that proposes to split it.
- Put the tasks in dependency order. The first task makes a thin path from end to end. The next tasks add to it.
- A step with no behavior (wiring, config, migration) gets no task. Put it in the first task that needs it.
- Do not write steps, code or class design: the red-green loop finds them.
- A task is self-contained: its reader sees only this task. Do not write "see AC-3" or "as in T2".
- Do not ask questions outside the interview. Missing decisions go to Open questions. A task that depends on one is `blocked`. Do not invent a value.

## Update

- The `## Decisions` of the task list are settled. Keep them unless the request changes them.
- Keep the `done` tasks as they are. An AC that changed or was removed in a `done` task gets a new task: change or remove that behavior. It keeps the spec's AC number. A changed decision that a `done` task uses also gets a new task: change the code to the new decision.
- Make all other tasks again from the current spec. Keep the number of a task whose behavior is the same. A `blocked` task whose question has an answer now becomes `todo`.
- A task with no behavior left becomes `obsolete`. Remove it from the Depends on of the other tasks.
- After the tasks, list the changed tasks.

## Output

- After the tasks, write Decisions (bullets: the shared technical choices), Assumptions (bullets) and Open questions (numbered). Write "None" in a section that has nothing.
- If the request or the environment names a tracker and a tool for it exists, first show the tasks and ask for a yes. Then create one subtask per task under the parent item. In update mode, find the existing subtasks by `T<n>`: change them in place and create only the new tasks. Put Decisions, Assumptions and Open questions in the parent item or a comment on it.
- If it names a file, write one file: `# <feature> tasks`, then one `## T<n>: <behavior>` section per task with a `Status:` line first, then `## Decisions`, `## Assumptions` and `## Open questions`.
- Else show the tasks in the conversation. Offer in one line to save them to a file or send them to a tool.
