# Debugger — MVP plan

Each phase: scope, interfaces touched, acceptance test (machine-checkable), human check.
A phase is closed only when its acceptance test passes inside `tools/test.sh`.

---

## Core rules (authoritative)

### Data
- **Tiles**: `floor`, `wall`, `hazard`, `goal`. Level `tiles` is an array of equal-length
  strings; `legend` maps each char to a tile. `S` etc. are not tiles — spawns are explicit.
- **Condition**: `{id, signal?, range, blocks}`. Projects `signal` onto every cell within
  Manhattan `range`, skipping wall tiles and blocked cells (no line-of-sight occlusion). `blocks: true` makes its cell read as `wall`.
- **Bug**: `{id, ruleset, glyph, palette_key}`. Rulesets are per bug type, not per bug.
- **Ruleset**: ordered `rules[]`, each `{when, do}`. `when` is one of
  `{at, tile}`, `{at, signal}`, `{at, no_signal}`, `{always: true}`. First match wins.
  Last rule must be `always`.
- **Level**: `tiles`, `legend`, `spawns[{bug, cell, facing}]`, `palette[{condition, count}]`,
  `placeable` (`all_floor` | list of cells), `fixed_conditions[{condition, cell}]`,
  `win`, `fail`, `tick_limit`, `title`, `hint`.
- **Placement legality**: floor cell, not a spawn cell, not occupied by a fixed or other
  placed condition, within palette counts, inside `placeable`.

### Tick
1. If WIN/FAIL already decided, `step()` is a no-op.
2. `tick += 1`.
3. Every *alive* bug senses the start-of-tick snapshot (`here/ahead/left/right`).
4. `RuleEngine.first_match` → rule index → action → intent.
5. Collisions resolve: a mover whose target is another alive bug's final cell, or who would swap places with another mover, stays put (blocked move, repeated to a fixpoint; goal/hazard cells exempt). Then intents apply in spawn order. `forward` into a wall: the bug stays put (not sensed, not traced).
6. Entering `goal` → `exited`. Entering `hazard` → `dead`.
7. Outcome: any dead → FAIL(`bug_on_hazard`, first dead bug). All exited → WIN.
   `tick >= tick_limit` → FAIL(`tick_limit`, first alive bug).

### Trace (JSONL)
- Line 1: `{"header": {level, placements, tunables_hash, engine}}`. Keys inside each line are
  emitted sorted (Godot `JSON.stringify`), so `bugs` precedes `t`.
- One line per tick: `{t, bugs:[{i, c:[x,y], f, s, r}]}`; `r` = rule index fired (-1 if
  not alive at sense time).
- Last line: `{result, reason, bug, tick}`.
- `Trace.digest()` = SHA-256 of the full JSONL text.

---

## P0 — Scaffold
**Scope**: repo, `project.godot`, `main.tscn` stub, the three docs, schemas for
level/bug/condition/rule, `SchemaValidator` (subset: type, required, properties,
additionalProperties, enum, items, minItems, maxItems, minimum, maximum, minLength,
oneOf), `SemanticValidator` (cross-refs, legend coverage, row widths, spawn legality,
last-rule-always), `DefRegistry`, `Tunables` resource, test runner, literal lint.

**Acceptance**
- `tools/test.sh` exits 0 with suites `schemas` and `lint` passing.
- Every file in `data/` validates. Every fixture in `tests/fixtures/bad/` fails with
  a specific expected error substring.
- Lint finds zero disallowed literals in `src/` + `tools/`, and the lint self-test
  (a planted literal) is detected.

**Human check**: schemas read sensibly; tunables boundary is right.

## P1 — Sim core
**Scope**: `src/core/*`, factories, `tools/cli.gd run`.

**Acceptance**
- `cli.gd -- run <level> --place ... --trace out.jsonl` prints the result and writes
  the trace.
- Same input twice → identical digest (in-process and across two CLI runs).
- `tests/fixtures/golden/*.jsonl` matches byte-for-byte (regen only by explicit
  decision).
- Unit tests: senses, first-match priority, bump, exit, death, tick limit, blocking
  condition, multi-bug spawn-order events.

**Human check**: run `--ascii` on a level and confirm bugs behave as the rules say.

## P2 — Solver / verifier
**Scope**: `src/solver/solver.gd`, `cli.gd solve [--write]`, `data/solutions/`.
Iterative deepening on placement count k = 0..palette total. Enumerate cell
combinations (ascending index) × condition-type assignments within palette counts.
Count all solutions at the minimum k (difficulty tie-break). Budget from tunables;
budget exhaustion = test failure, not "unsolvable".

**Acceptance**
- Every level in `data/levels/` is solvable within budget.
- Every level has min size ≥ 1 (not solvable with zero placements).
- Fresh solve `min_size` and `solution_count` equal the checked-in `data/solutions/<id>.json`,
  and replaying the stored placements gives WIN.

**Human check**: spot-check one solution with `--ascii`.

## P3 — Minimal view
**Scope**: `src/view/*`. Built in code from `main.tscn` stub. Level list, grid draw
(abstract geometry), palette with remaining counts, click to place / right-click
to remove, Run / Step / Reset / Prev-tick, signal overlay toggle, per-bug rule
readout, failing bug highlight, optimum display ("N used, best M"), progress saved
to `user://`. Tunables hot-reload by polling file mtime.

**Acceptance**
- Headless view test: load level 1, place the stored solution through the view API,
  run to completion → view reports WIN; load a failing setup → view highlights the
  failing bug index reported by the sim.
- Scene tree builds with zero errors headless.

**Human check**: play level 1 end to end in the editor build.

## P4 — Content
**Scope**: 10 levels in `data/levels/`, ids `l01`..`l10`, using all bug types and
conditions. Teaching order: one new idea per level for 1–5, combinations 6–10.

**Acceptance**
- All 10 pass P2 acceptance.
- Ordered by `min_size` ascending (ties in any order): `l01`..`l10` order matches.
- `solve` must not report `BUDGET` or `MAX_K` for any level.
- Each level introduces or combines at most two concepts (checked by human).

**Human check**: play 3 levels; flag any that feel like trial-and-error.

---

## Post-MVP (not in scope)
Player-editable rule order, a bug-sees-bug sense, RNG, level editor, daily puzzles,
share codes, audio, animation.
