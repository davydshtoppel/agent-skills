---
name: test-driven-development
description: 'Test-driven development (red, green, refactor). Use this before you edit production code for any bug fix, new feature or behavior change, and when you implement a spec, plan, task, issue or acceptance criteria, even if the user does not mention tests. Also when the user says TDD, test-first or red-green. Not for docs, config or throwaway spike code.'
argument-hint: '[task, issue, spec or plan]'
---

# Test-driven development

A test that you saw fail, then pass, proves the change. Your own judgement does not.

## When

| Change | Do |
|---|---|
| Bug fix | Write a test that reproduces the bug. See it fail. Then fix. If it passes, it does not reproduce the bug: change the test or ask. |
| New or changed behavior | Loop below, one behavior per cycle. |
| Spec with more than 5 ACs, or a whole task list | Stop before the first test. A spec: say that it must be split into tasks first, one task per run, so that one run fits in the context. A task list: ask which task, and recommend the first `todo` task whose dependencies are all `done`. Do all of it in one run only if the user asks. |
| One task of a task list | The size guard above does not apply. Of the task list, read only this task, and of the other tasks only the title, status and dependencies. If the task is blocked or a dependency is not done, say so and continue only if the user says yes. Its Decisions are settled: do not decide them again. One cycle per AC of the task. Do not start the next task. |
| Spec, plan or issue with acceptance criteria | Loop below, one cycle per AC, in dependency order. Expected values come from the AC. A step with no behavior (wiring, config, migration) gets no cycle: the next behavior tests it. |
| Pure refactor | No new test. Run the tests of the area before and after. |
| No test setup, UI layout, spike | Skip TDD. Say so in one line. |

## Before the first test

- Find the test command. Run only the tests of the area. Note the failures that already exist: they are the baseline, not yours.
- Follow the project test conventions and rule files. Read one existing test next to the code first.
- Pick the seam: the public interface that a caller uses. Test there, never private methods or internals. If the seam is unclear, ask the user.

## Loop

1. **Red.** Write one test for one behavior. For a new type or method, first add a stub that compiles and throws a not-implemented error. Run the test. It must fail because the behavior is missing: a failed assertion, or the stub's not-implemented error. A compile, import or setup error is not red.
2. **Green.** Write the least code that passes the test. No code for a future test. Run the test, then the tests of the area: no new failures compared with the baseline.
3. **Refactor.** Clean only the code of this change. The tests stay green.
4. Next behavior. Let what you learned change the next test. Do not write all tests first.

## Rules

- Expected values are literals from the spec, the issue or a worked example. Never compute them the way the code does.
- Mock what the project test conventions mock. With no convention, use real objects and mock only system boundaries: network, external APIs, time, randomness.
- Do not change an expected value, skip, disable or delete a test to get green. Exception: the requested change makes an existing test wrong. Name it and the reason in your reply. If you only think a test is wrong, ask the user.
- An unclear or blocked AC gets no invented value. Ask, or skip it and list it at the end.
- A plan's test list is the minimum. List each test you add beyond it.
- A calling workflow (plan, orchestrator, role prompt) wins on scope, order, verification and how to report. If you cannot ask the user, report the problem instead. Never rewrite a reproduction test to force red.

## Finish

1. Run the test suite of the module once. Fix new failures.
2. List the new tests (with a spec: AC to test) and confirm you saw each one fail first.
3. With a task of a task list: if every AC of the task has a passing test and no new failure is left, set it to done where it lives. In a file: its `Status:` line. In a tracker: show the change, ask for a yes, then set its done status with its tool. Else do not change its status and name the missing ACs. If you cannot set the status, say so. Name the next `todo` task whose dependencies are all `done`.
