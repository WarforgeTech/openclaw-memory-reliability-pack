# OpenClaw Memory Reliability Pack Overview

## The Problem

Many OpenClaw users run into the same trust problem:

- the bot remembers some things, but not enough of the right things
- state given in conversation can remain in chat history instead of being written durably
- fresh sessions can answer from stale semantic recall instead of current state
- completed tasks can appear again in "what's left" answers

That makes OpenClaw feel unreliable for real work.

## What This Pack Does

This pack adds a small reliability layer to OpenClaw by making a few workspace files the canonical source of truth:

- `PROJECTS.md`
- `TASKS.md`
- `MEMORY.md`
- a managed memory block in `AGENTS.md`

The pack tells OpenClaw to:

- write project and task state durably before replying
- read canonical files before answering focus, memory, and task questions
- treat closed tasks as closed unless the user explicitly asks about completed work

## Why This Exists

This pack was built to address the real failure mode described in [OpenClaw issue #48711](https://github.com/openclaw/openclaw/issues/48711).

The core idea is simple:

- fuzzy recall can be helpful
- fuzzy recall should not outrank canonical current state

So this pack keeps OpenClaw's memory features, but gives them a clearer source of truth.

## What This Does Not Mean

This is not a fork of OpenClaw.

This is not a second task system that competes with OpenClaw.

This is not a large architecture redesign.

It is a workspace-layer reliability pack meant to make current OpenClaw behavior safer and more predictable today.

## If OpenClaw Fixes This Upstream Later

If OpenClaw eventually solves these problems natively, this pack becomes optional.

Recommended path:

1. upgrade OpenClaw in a safe environment
2. rerun the verifier from this pack
3. compare native behavior to pack-assisted behavior
4. remove the pack only after native behavior proves reliable for your workflow

Until then, this pack is a practical safety layer.
