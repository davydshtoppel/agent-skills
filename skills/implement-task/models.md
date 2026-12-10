# implement-task platforms

Read this file once per session: at the preflight, before the first subagent start.

## Models

Find the row of your platform. Set the model of each subagent to the value in the column of its role.

| Platform | implementer | reviewer |
|---|---|---|
| Claude Code | `sonnet` | `opus` |
| GitHub Copilot | `claude-sonnet-5.5` | `claude-opus-5.5` |
| other | a mid-size coding model | the strongest model |

On an `other` platform, pick a concrete model id of that kind.

## No subagent tool

If the preflight finds no tool to start a subagent, tell the user the fix for the platform:

| Platform | Fix |
|---|---|
| VS Code (Copilot) | Enable the `agent` tool. |
| IntelliJ, Copilot CLI | Update Copilot. |
| other | Enable or update the subagent tool of the platform. |
