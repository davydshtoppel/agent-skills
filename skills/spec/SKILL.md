---
name: spec
description: 'Writes or updates a spec (what to build, not how) from the conversation, a note, an issue or an existing spec, and asks the open decisions first. Use when the user asks to write, draft or update a spec or runs /spec. Not for test specs, OpenAPI or other machine-readable specifications.'
argument-hint: '[task, issue, file or target]'
---

# Spec

A spec says what to build and how to check it. It does not say how to build it.

## Input

- The source is the conversation, a note, an issue or an existing spec. Read the source and the code that the task touches.
- A fact is what the code or the source states. A guess from the code is an assumption.
- Keep the decisions of the source, except the ones the request or the conversation changes.

## Interview

- Before you write, start the `interview` skill for the open decisions below. Claude Code: use the Skill tool. Else read `../interview/SKILL.md` and follow it. Give it this scope: Goal, Scope, Non-goals and the behavior in the ACs. No implementation.
- Ask only about a decision that is in this scope, that the request makes or changes, that neither the source nor the code answers, and that was not asked in this conversation yet. In update mode, the open questions of the source are not asked again unless the user asks for answers to them.
- Do not start it when no such decision exists, the request says "no questions", you cannot ask the user (for example in a subagent), or the interview skill is not installed. Then missing decisions go to Open questions.

## Format

Start with a title: `# <feature name>`. Then use these sections in this order. Write "None" in a section that has nothing.

| Section | Content |
|---|---|
| Goal | One or two sentences: the problem and the result for the user. |
| Context | The facts the reader needs: current behavior, constraints, links from the source. |
| Scope | Bullets: what the change includes. |
| Non-goals | Bullets: what the change does not include. |
| Acceptance criteria | `AC-1`, `AC-2`, …: each one Given / When / Then, testable, one behavior. |
| Assumptions | Bullets: what you took as true without a source. |
| Open questions | Numbered: the decisions that are missing. |

Example AC: `AC-1: Given a logged-in user, When they press Export, Then a CSV file with all visible rows downloads.`

## Rules

- Do not ask questions outside the interview.
- Do not write implementation design (files, classes, steps, tasks): a spec must stay valid when the design changes. Show the implementation decisions of the conversation in the conversation only, under "Not in the spec (implementation)". Never write them to the target.
- Every Scope bullet has at least one AC. If its behavior is an open question, write `AC-n: blocked by open question <k>`. Do not invent a value.
- An AC never covers a Non-goal. Keep it short. Use the user's terms and the language of the request.

## Update

- Keep the structure of the source. Change only what the request or the conversation changes. Convert to this format only when the user asks.
- Move each answered open question into its section. Keep the existing AC numbers. Give a new AC the next free number.
- After the spec, list the changed decisions.

## Output

- If the request or the environment names a target (a file path, an issue tracker, a tool), write the spec there with the tool for it. If no tool for it exists, show the spec and say so.
- Else show the spec in the conversation. Offer in one line to save it to a file or send it to a tool.
