# Epochs (working title)

A single-player-first, third-person 3D fantasy RPG for desktop, with optional co-op, built in Godot. Built by a team of two: Peter (design, decisions, playtesting) and Claude.

## Where things are

- `docs/feel-test-brief.md`: **the current task.** Start here.
- **The design doc in Claude Docs is the source of truth.** If a file in this repo disagrees with it, the design doc wins.
- `docs/design-summary.md`: a pointer to the design doc. It was written for the old browser stack and may be out of date.
- `docs/reports/`: the reports from finished milestones, kept as history.
- `legacy/`: the superseded browser prototype (TypeScript, PixiJS, grid-and-tick combat) and its plans. **Read-only reference: never build, run or edit it.** See `legacy/README.md`.

**Never invent game rules.** If the code needs a design decision the design doc doesn't answer, stop and ask Peter.

## Current phase

The feel test (Godot): see `docs/feel-test-brief.md`. Milestone F.1 (project, camera, movement, look) is built on `feel-test-f1` and in playtesting; it is not merged. Its spec and plan are in `docs/superpowers/`; where they disagree, `2026-12-25-feel-test-f1-playtest-1.md` (jump, stepping up, snappier movement) wins.

## Stack

- Engine: Godot 4.8 (standard build, not .NET), Forward+ renderer, Jolt physics.
- Language: GDScript with static types everywhere (`var speed: float = 5.0`, typed parameters and return values). The `untyped_declaration` warning is on.
- Tests: GUT 9.7.1, vendored in `game/addons/gut/`. Run headless from the command line.
- Editor connection: Godot AI 4.6.2, vendored in `game/addons/godot_ai/`. Its editor plugin works only while the Godot editor is open and listens only on this machine, and it stays off in headless runs. A small game helper autoload (`_mcp_game_helper`) still loads in every run, headless included, and prints one line. Keep its telemetry off, and don't update it without asking Peter.
- **Ask Peter before adding any addon or dependency.** Record every outside asset in `game/CREDITS.md`.
- Rules (movement, combat maths, camera maths) live in plain `RefCounted` scripts with no nodes, and are tested. Nodes call into them. Judge feel by playing.
- Every feel number lives in one Resource, `game/tuning/feel.tres`, edited live by the F1 debug panel. Nothing that changes feel is hard-coded.
- Git: `game/.godot/` is never committed; `.uid` and `.import` files are.

## Layout

```
game/
  project.godot   Forward+, Jolt, input map, main scene
  CREDITS.md      every outside asset: source, author, license
  addons/gut/     the test framework (vendored)
  addons/godot_ai/  the editor connection (vendored)
  tuning/         FeelTuning resource and feel.tres
  rules/          plain scripts with no nodes
  actors/player/  camera/  arena/  ui/  look/   scenes and their scripts
  assets/         the placeholder character, animations and sounds
  tools/          make_sounds.gd, which generates the placeholder sounds
  tests/          GUT tests: test_*.gd
```

## Commands

Run from the repo root in Git Bash. `GODOT` is a user environment variable holding the path to the Godot 4.8 console executable (portable build outside the repo, e.g. `C:\tools\godot\`).

- Import (after adding files or `class_name` scripts): `"$GODOT" --headless --path game --import`
- Tests: `"$GODOT" --headless --path game -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`. Exit code 0 means pass, 1 means a test failed.
- Play: `"$GODOT" --path game`
- GUT itself skips a test script that fails to parse and still exits 0. `tests/test_scripts_load.gd` closes that gap: it loads every `.gd` outside `addons/`, fails naming any that don't, and fails any `tests/test_*.gd` that doesn't extend `GutTest`. Keep it.

## Working style

- Small steps. Every session ends with something that runs and tests that pass.
- One branch per milestone. Merge to `main` only when Peter approves.
- Prefer few dependencies. Ask Peter before adding a large one.
- Name things after game concepts.
- Write tests for rules, especially anything deterministic.
- Content is data, not code, wherever the design allows.
- At the end of each milestone, write a short report in `docs/reports/`: what was built, how to run it, what to check by hand, and any open design questions. Peter brings these back to the design conversation.
