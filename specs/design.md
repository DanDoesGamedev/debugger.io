# Debugger — Design

> **One line:** Place conditions on a grid, run a deterministic simulation of reflex-agent bugs, find why they fail, fix it, rerun.

| Status | Size | Players | Stack | Based on |
|---|---|---|---|---|
| Active | weekend | solo | Godot 4.6, GDScript | Human Resource Machine, 7 Billion Humans, PuzzleScript, Braitenberg |

**Kill if:** playtesters can't solve level 3 without hints.

The authoritative rules and acceptance tests are in [`mvp-plan.md`](mvp-plan.md). This file is the hub-template summary.

---

## 1. Core loop

```mermaid
flowchart LR
  A[Pick level] --> B[Place conditions] --> C[Run sim] --> D{All bugs exited?}
  D -- no --> E[Read trace, inspect failing bug] --> B
  D -- yes --> F[Solved, next level]
```

- **Hook:** bugs follow fixed reflex rules; you change the world, not the bugs.
- **Fail state:** any bug dies on a hazard, or the tick limit is reached.
- **Win state:** every bug reaches a goal ring.

## 2. Rules

- Each tick every bug senses the start-of-tick snapshot, the first matching rule wins, then all moves apply in spawn order.
- No randomness; the same placements give a byte-identical trace.
- Full sense/action vocabulary: `mvp-plan.md`.

## 3. Content as data

Levels, bugs, conditions and rulesets are JSON under `data/`, schema-validated. Feel constants live in `tunables/tunables.tres` (not `tunables.json`; see `decisions.md`).

## 4. Screens

```mermaid
flowchart LR
  L[Level list + board] --> R[Run / step / replay] --> L
```

## 5. MVP (first build)

- [x] Sim core, solver, minimal view, 10 solver-verified levels (P0-P4)
- [ ] Responsive / phone layout
- [ ] Win-state frames for the hub carousel

## 6. Roadmap

| # | Issue | Status |
|---|---|---|
| | Epic | Active |

## 7. Inspiration

- **Prior art:** Human Resource Machine and 7 Billion Humans (program the agent), PuzzleScript (rule rewriting), Braitenberg vehicles (reflex agents).

## 8. Open questions

- [ ] Phone layout: responsive UI or landscape-only? Decided by Dan after playtests.

---

Decisions go in [`decisions.md`](decisions.md) (append-only).
