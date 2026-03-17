# OpenClaw Memory Pack Handoff

## What To Send

Send the latest generated zip:

- `openclaw-memory-reliability-pack-*.zip`

Inside it are:

- `README.md`
- `HANDOFF.md`
- `OVERVIEW.md`
- `install-openclaw-memory-reliability-pack.sh`
- `verify-openclaw-memory-reliability-pack.sh`
- `collect-openclaw-memory-pack-debug.sh`
- `uninstall-openclaw-memory-reliability-pack.sh`
- `smoke-test-openclaw-memory-reliability-pack.sh`
- `memory-reliability-pack/` templates

## What To Say

Use this message:

```text
This package adds a reliability layer to OpenClaw so important project state, tasks, and durable memory live in canonical files instead of relying too heavily on chat history or fuzzy recall.

It is designed to address three common failure modes:
- state given in conversation does not always get written durably
- fresh sessions can answer from stale semantic memory instead of current file state
- completed tasks can leak into “what’s left” answers

This package does not replace OpenClaw. It makes OpenClaw more predictable by using PROJECTS.md, TASKS.md, MEMORY.md, and a managed AGENTS.md block.

Please follow the README exactly. Start with the dry-run command first so you can confirm it detected the real workspace before anything is changed. Do not trust the install unless the verifier passes.
```

## What Command They Run First

From inside the unzipped folder:

```bash
bash install-openclaw-memory-reliability-pack.sh --dry-run
```

If they already know the profile:

```bash
bash install-openclaw-memory-reliability-pack.sh --profile THEIR_PROFILE_NAME --dry-run
```

The dry-run output must show the correct production workspace before they continue.

## What They Run Next

Install:

```bash
bash install-openclaw-memory-reliability-pack.sh --profile THEIR_PROFILE_NAME
```

Verify:

```bash
bash verify-openclaw-memory-reliability-pack.sh --profile THEIR_PROFILE_NAME
```

If verification fails:

```bash
bash collect-openclaw-memory-pack-debug.sh --profile THEIR_PROFILE_NAME
```

If they need to run the Railway gate from a local workstation:

```bash
railway login --browserless
bash railway-gate-openclaw-memory-reliability-pack.sh --project THEIR_PROJECT --service THEIR_SERVICE --environment THEIR_ENVIRONMENT
```

## What Success Looks Like

Within a few minutes they should have:

- the managed memory block in `AGENTS.md`
- `PROJECTS.md`, `TASKS.md`, and `MEMORY.md` present in the real workspace
- a passing verify run that independently checks:
  - fresh-session recall from canonical files
  - no closed-task leakage into open-task answers
  - seeded state written durably to files

## What To Avoid

- do not steer them into a throwaway test profile unless they explicitly ask for one
- do not rely on the bot saying "it worked" without running `verify-openclaw-memory-reliability-pack.sh`
- do not assume the workspace is `~/.openclaw-<profile>/workspace` if dry-run reports a different configured workspace

## Optional Safe Test First

If they want a throwaway smoke profile:

```bash
bash smoke-test-openclaw-memory-reliability-pack.sh --profile mempack-smoke
```

## If OpenClaw Fixes This Upstream Later

Tell them to:

1. upgrade OpenClaw in a safe environment
2. rerun the verifier
3. compare native behavior against the pack-assisted behavior
4. uninstall the pack only if native behavior is now consistently correct

## Rollback

If they need to undo the pack:

```bash
bash uninstall-openclaw-memory-reliability-pack.sh --profile THEIR_PROFILE_NAME
```
