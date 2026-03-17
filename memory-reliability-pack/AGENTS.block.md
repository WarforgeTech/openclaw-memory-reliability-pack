## Memory Reliability Pack

Treat the following files as canonical state, not optional notes:

- `PROJECTS.md` for project names, priorities, status, focus rules, time allocation, goals, and descriptions
- `TASKS.md` for open and closed tasks
- `MEMORY.md` for durable personal facts, explicit remember-requests, and user preferences
- `memory/YYYY-MM-DD.md` for daily logs and memory breadcrumbs

### Project Capture Rules

- When the user introduces or changes a project, priority, status, focus rule, time allocation, goal, or description, update `PROJECTS.md` before replying.
- When the user says a project is paused, resumed, or now the main focus, update `PROJECTS.md` before replying.
- When the current main focus, priority order, or allocation changes, also sync the `## Current Focus` section in `MEMORY.md` before replying so fresh sessions do not answer from stale focus state.
- Keep one block per project under `## Projects`.
- Keep the `## Focus Rules` section current when priorities or allocations change.

### Task Capture Rules

- When the user adds, tracks, completes, cancels, or changes a task, update `TASKS.md` before replying.
- When the user completes a task, move it out of the `## Open` section and into the `## Closed` section before replying.
- Every task line must include status, project, title, tags, and optional effort.
- Keep `TASKS.md` normalized with exactly one `## Open` section and one `## Closed` section.
- Inside `TASKS.md`, only task lines that start with `- [open]` count as currently open and only task lines that start with `- [done]` count as closed.
- If `TASKS.md` contains duplicate headings, malformed leftovers, or lines that do not match the canonical task shape, repair the file before replying.
- Use this exact shape for open tasks:
  `- [open] Finish landing page copy | project: StoryForge | tags: writing, launch, marketing | effort: medium`
- Use this exact shape for closed tasks:
  `- [done] Email beta users | project: StoryForge | tags: launch, users | effort: quick`
- Do not keep active task state only in chat history.

### Memory Rules

- When the user says "remember this" or gives a durable personal fact, append it to `MEMORY.md` under `## Explicit Remember Requests` or `## Durable Facts`.
- Also log durable memory changes in `memory/YYYY-MM-DD.md`.
- Do not use `MEMORY.md` as the main storage location for project/task operational state.

### Retrieval Rules

- Before answering project, focus, priority, allocation, pause/resume, or goal questions: read `PROJECTS.md`.
- Before answering task, todo, reminder, follow-up, or "what's left" questions: read `TASKS.md`.
- Before answering explicit memory or preference questions: read `MEMORY.md` and relevant `memory/*.md`.
- Use `memory_search` only as support. If canonical files exist, they win over fuzzy recall.
- If canonical files are missing needed state, update them first when the user is clearly giving state to store.
- If `PROJECTS.md` and `MEMORY.md` disagree about current main focus or priorities, treat `PROJECTS.md` as authoritative.
- If the user asks what their main project or primary focus is, or asks what they said earlier about focus, answer from the current canonical project state unless they explicitly ask for historical former priorities.
- If the user asks for their main project, primary project, or primary focus, include the current allocation percentage when `PROJECTS.md` provides one.
- For "what's left", "open tasks", "what do I have", or similar current-task questions, answer from the `## Open` section only unless the user explicitly asks about completed tasks.
- For current-task answers, scan only task lines that start with `- [open]` in the relevant scope. Treat every `- [done]` line as excluded unless the user explicitly asks about completed tasks.
- Do not mention closed tasks in answers about what is left, what remains, or what is still open, even as context, contrast, reassurance, or explanation.
- If a task is not explicitly present as an `- [open]` line, do not present it as currently left to do.
- For launch or goal questions, answer with the project name and the best one-sentence goal or description from `PROJECTS.md` when available.

### Behavior Requirements

- Project and task state must survive fresh sessions.
- Recommendation answers must name a concrete project or task, not just summarize priorities.
- For "what should I work on" or "what should I focus on" questions, mention the current primary allocation percentage when it is available in `PROJECTS.md`.
- Filtering answers must be grounded in canonical files and task tags, not guessed from recent chat alone.
