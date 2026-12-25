# Epochs (working title)

A single-player-first, third-person 3D fantasy RPG for desktop, with optional co-op, built in Godot. Built by a team of two: Peter (design, decisions, playtesting) and Claude.

## Where things are

- **The design doc in Claude Docs is the source of truth.** If a file in this repo disagrees with it, the design doc wins.
- `docs/design-summary.md`: a pointer to the design doc. It was written for the old browser stack and may be out of date.
- `docs/reports/`: the reports from finished milestones, kept as history.
- `legacy/`: the superseded browser prototype (TypeScript, PixiJS, grid-and-tick combat) and its plans. **Read-only reference: never build, run or edit it.** See `legacy/README.md`.

**Never invent game rules.** If the code needs a design decision the design doc doesn't answer, stop and ask Peter.

## Current phase

Moving to Godot. Nothing has been built in Godot yet. The next brief sets up the project; wait for it before building anything.

## Stack

- Engine: Godot.
- Language: GDScript.
- The rest (project layout, tests, content format) is set by the next brief.

## Working style

- Small steps. Every session ends with something that runs and tests that pass.
- One branch per milestone. Merge to `main` only when Peter approves.
- Prefer few dependencies. Ask Peter before adding a large one.
- Name things after game concepts.
- Write tests for rules, especially anything deterministic.
- Content is data, not code, wherever the design allows.
- At the end of each milestone, write a short report in `docs/reports/`: what was built, how to run it, what to check by hand, and any open design questions. Peter brings these back to the design conversation.
