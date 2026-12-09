# Atelier platforms

Read this file once per session: at the preflight, before the first subagent start.

## Models

Find the row of your platform. Set the model of each subagent to the value in the column of its role. Log that value as `model`.

| Platform | explorer | implementer | reviewer |
|---|---|---|---|
| Claude Code | `haiku` | `sonnet` | `opus` |
| GitHub Copilot | `gpt-6-luna` | `claude-sonnet-5.5` | `claude-opus-5.5` |
| other | the fastest low-cost model | a mid-size coding model | the strongest model |

On an `other` platform, pick a concrete model id of that kind. Pass and log the id, never the description.

## No subagent tool

If the preflight finds no tool to start a subagent, tell the user the fix for the platform:

| Platform | Fix |
|---|---|
| VS Code (Copilot) | Enable the `agent` tool. |
| IntelliJ, Copilot CLI | Update Copilot. |
| other | Enable or update the subagent tool of the platform. |
