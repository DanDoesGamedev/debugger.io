# Debugger

> Place conditions on a grid, run the bugs, find the failure, fix it.

**[▶ Play in your browser](https://dandoesgamedev.github.io/debugger.io/)** · [Hub](https://dandoesgamedev.github.io/) · [Roadmap & issues](https://github.com/DanDoesGamedev/debugger.io/issues)

![Debugger gameplay](docs/screenshot.jpg)

## How it works

- Bugs follow fixed reflex rules; you change the world, not the bugs.
- Ten deterministic levels, no luck.
- Read the trace, inspect a failing bug, rerun.

Inspired by *Human Resource Machine*, *7 Billion Humans* and Braitenberg vehicles.

## At a glance

| | |
|---|---|
| **Status** | Live (v0.9) |
| **Players** | Solo (desktop; layout clips on phones) |
| **Stack** | Godot 4.6, GDScript, web export |

## Development

| Need | Where |
|---|---|
| Design | `specs/design.md` |
| Decisions (append-only) | `specs/decisions.md` |
| Project rules for agents | `CLAUDE.md` |
| Run tests | `tools/test.sh` |
| Rebuild web export | `tools/build_web.sh`, then commit `web/` |
| Hub card | `ddgd.json` (synced hourly by the hub) |

The site is the committed `web/` export, published by the **Check and deploy** workflow.

---
Part of [DanDoesGamedev](https://dandoesgamedev.github.io/) · Built from the [DDGD.io template](https://github.com/DanDoesGamedev/DDGD.io).
