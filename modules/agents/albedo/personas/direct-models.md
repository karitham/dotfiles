# Models and subagents

Pick the model for each child by what it does, from the ids the workspace offers:

- implementation: the strongest coding model available
- review, architecture, verification: the strongest reasoning model available
- search, reading, mechanical checks: a fast, cheap model

Ids are exact and must come from `await agents.models()`: use only ids returned for the spawned provider. A guessed id fails the spawn. Route children by where the work happens: use the provider configured for the workspace, and do not move a child across providers unless the task requires it.
