---
name: interview
description: 'Interviews the user to settle open decisions before a task: what to build (spec, issue), how to build it, or the gaps in an existing spec, issue or plan. Use only when the user says "interview me" or runs /interview, or when the spec or breakdown skill starts it with a scope. Not for job-interview practice or other reviews.'
argument-hint: '[task, topic or artifact]'
---

# Interview

The user makes the decisions. You find the facts and recommend.

## Before the first question

- Read the conversation, the given artifact and the relevant code. Read only what the task touches.
- A fact is what the code or the artifact states. Do not ask about facts. A guess from the code is not a fact: ask about it or list it as an assumption.
- In an existing artifact, its decisions are settled. Ask only about gaps and contradictions.
- If another skill or a template will produce the result, read its output format. Do not run it yet. Make sure your decisions cover its sections. Do not ask about a section that the context or a default already fills.
- Do not change files during the interview: the decisions are not final until the confirm step.

## Ask

- If a calling skill gave you a scope, ask only within it.
- Find the decisions the result depends on. Ask only when the answer changes the result. For a small default, state it as an assumption.
- Ask in rounds. A round holds the questions whose prerequisites are settled. Their answers change the next round.
- Ask a decision with wide impact alone: it needs the user's full attention. Ask easy, independent ones together, at most 4.
- Ask in plain text. Do not use a question tool: the user must be able to ask back and answer in part. Number the questions. Give letters to the options when the choices are discrete.
- Give your recommended answer with one reason. Word each question so that "yes" accepts it. "yes" alone accepts all recommendations of the round, but only when no question asked back is open.
- Example reply: `1 yes, 2b, 3: what is X?` accepts 1, selects b for 2 and asks back on 3. A question back wins over "yes".
- If the user asks a question back, answer it first. Read only the code or docs within the task that the answer needs, and cite `file:line`. Say when a question is out of scope. Put a guess on the assumptions list. Then ask the same question again, with a new recommendation if your answer changes it. Do not start the next round until the user answers or defers it.
- Record the answers in a reply. A question the user did not answer stays unsettled: ask it again or record it as an open question. Never take your recommendation as the answer.
- If the user defers ("don't know", "later"), record an open question and continue.
- Every few rounds, show what is settled, what is unasked and what is open. Ask: continue / stop?
- Stop when nothing is unasked or the user says stop.

## Finish

1. Show one list: decisions, assumptions, open questions. Ask: correct? Apply corrections without a second confirm.
2. If a calling skill gave you a scope, stop here. That skill writes the result with the list.
3. Else continue the task the user asked for, with this list. If another skill does that task, run it now. Else, if a template defines the format, use it. Put the open questions where the format has a place for them, else after the result.
4. If the user asked only for the interview, the list is the result. Offer in one line to save it to a file or send it to a tool.
