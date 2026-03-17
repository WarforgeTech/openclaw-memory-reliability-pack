# Bug Report: Task and Memory Recall Is Often Too Weak to Trust Across Real Conversations

## Summary

OpenClaw can remember too little in realistic task and memory workflows, especially after fresh sessions, state mutations, and broad natural-language recall prompts. In practice this means users cannot reliably trust it to:

- remember project priorities
- remember explicit "remember this" requests
- retrieve open tasks correctly after updates
- keep current focus aligned with the latest state

This issue was investigated because multiple users, including us, ended up building separate task or memory systems outside OpenClaw after repeated recall failures.

## What Happened

Using a live evaluation harness against a real running OpenClaw profile, we found that memory and task reliability broke in several ways:

1. Seeded project/task state was not always durably captured strongly enough to support later retrieval.
2. Fresh-session recall could answer from stale memory instead of the current canonical state.
3. "What's left" style task questions could include completed tasks unless the workspace rules were made more explicit.
4. Long session ids could trigger a provider-side prompt cache key limit and surface as a misleading `context_overflow` failure instead of a clear validation error.

The practical user impact is that OpenClaw feels like it remembers very few things, or remembers them inconsistently enough that users stop trusting it.

## Expected Behavior

When users give OpenClaw project state, task lists, priorities, goals, and explicit remember-requests through normal conversation, it should:

- durably capture that state
- retrieve it consistently in the same session and fresh sessions
- reflect mutations like add task, complete task, pause project, change focus
- avoid answering from stale or superseded memory
- handle realistic natural-language prompts, not only tightly phrased queries

## Steps To Reproduce

1. Start a fresh OpenClaw profile with working model auth and embeddings.
2. Seed project/task/memory state through normal agent conversation.
3. Ask retrieval questions in the same session.
4. Ask persistence questions again in fresh sessions.
5. Mutate the state through conversation:
   - add a task
   - complete a task
   - pause a project
   - change the primary focus
6. Ask follow-up recall and recommendation questions.
7. Review both the agent responses and persisted workspace artifacts.

The live gate command we used:

```bash
OPENCLAW_LIVE_MEMORY_GATE_PROFILE=<test-profile> pnpm test:live:memory-gate
```

We also validated the same gate against a second fresh profile:

```bash
OPENCLAW_LIVE_MEMORY_GATE_PROFILE=<fresh-test-profile> pnpm test:live:memory-gate
```

## Test Method

We used a live conversation-based evaluation harness that talks to the real agent via:

```bash
openclaw --profile <profile> agent --session-id <id> --message "<prompt>" --json
```

The harness runs:

- bootstrap/seed scenarios
- same-session retrieval scenarios
- fresh-session persistence scenarios
- mutation scenarios
- drift scenarios with unrelated turns in between

The datasets included:

- a static retrieval persona/project/task dataset (`Alex Carter`)
- a stateful mutation dataset (`Jordan Hayes`)

The harness validates both:

- the raw agent response
- canonical workspace artifacts such as `PROJECTS.md`, `TASKS.md`, `MEMORY.md`, and `memory/YYYY-MM-DD.md`

## Actual Results

Without additional workspace-level guardrails, the live gate exposed three reliability problems:

### 1. Seed-time durability was not strong enough

Expected:
- seeded project/task/memory state should persist into canonical files and remain available for later retrieval

Actual:
- some seeded state was not durably captured strongly enough to support reliable later recall

### 2. Fresh-session recall could drift from current state

Expected:
- fresh sessions should answer using the latest known state

Actual:
- current focus and related answers could come back from stale memory instead of the newest project/task state

### 3. Open-task retrieval could leak completed work

Expected:
- "what's left" style questions should default to open tasks only

Actual:
- completed tasks could still appear unless the workspace instructions explicitly forced open-only task reads

### 4. Long session ids produced a misleading error

Expected:
- if a session id or cache key is invalid for provider constraints, the error should clearly identify that limit

Actual:
- long session ids could trigger a provider-side prompt cache key limit and surface as `context_overflow`, which made debugging much harder

## Environment

- OpenClaw version tested: `2026.3.13`
- OS: macOS
- Install method: global npm install plus local profile workspaces
- Primary model during testing: `openai-codex/gpt-5.4`
- Embeddings enabled: yes
- Profiles used: one long-lived test profile and one fresh smoke-test profile

The live gate now records environment metadata in its report so these fields are captured directly in the artifacts.

## Evidence

Live gate artifacts:

- `<repo>/.artifacts/live-memory-gate/`

Example passing reports from the stabilized workaround path:

- `live-memory-gate-2026-03-17T03-00-17.189Z.md`
- `live-memory-gate-2026-03-17T03-30-37.647Z.md`

These reports are useful because they show:

- the exact prompts sent
- the raw agent responses
- per-step pass/fail results
- artifact validation results
- environment and rerun metadata

## Why This Matters

This is not just a prompt-quality issue. It affects user trust.

When OpenClaw remembers too little, or recalls inconsistently, users compensate by building separate task and memory systems. Those systems then compete with OpenClaw instead of integrating with it. That makes the product harder to trust and harder to operate.

## Suggested Upstream Fix Areas

1. Make durable capture of project/task state more reliable when users provide it in normal conversation.
2. Prefer current canonical state over stale semantic memory for fresh-session recall.
3. Treat open-task retrieval as the default for "what's left" style questions unless the user explicitly asks for completed items.
4. Surface provider-side session/cache-key limits as clear input validation errors, not `context_overflow`.
5. Consider shipping or documenting a canonical workspace-state pattern for projects, tasks, and explicit memories so users do not need to invent competing systems.

## Additional Context

We were able to stabilize behavior with a lightweight workspace-level reliability pack and a live gate, without a major architecture redesign. That workaround is useful, but the underlying product issue remains: by default, many OpenClaw installs appear to remember very few things or retrieve them too inconsistently to trust.
