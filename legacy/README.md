# Legacy: the browser prototype

**Reference only. Never build, run or edit anything in this folder.** It is kept so the design and the tests can be read later. Nothing here is part of the current game.

## What this was

The first version of Epochs: a browser MMO for up to 100 players, written in TypeScript.

- `browser-prototype/`: the whole codebase. An npm-workspaces monorepo with a `ws` world server, a Vite and PixiJS client, pure shared rules, a content checker, and JSON content validated with Zod. Combat ran on a tile grid in 250 ms ticks.
- `docs/`: the plans and briefs for that stack.
  - `phase-0-brief.md`: the Phase 0 foundations brief (project setup, the ticking grid, the content checker).
  - `phase-2-brief.md`: the Phase 2 combat prototype brief. This copy includes Peter's 2.1 playtest decisions.
  - `technical-plan.md` and `implementation-plan.md`: the architecture and the phase plan for the browser MMO.
  - `specs/` and `plans/`: the designs and plans for every milestone of the prototype. Phase 0's are the ticking grid, movement speeds and the content checker, all built. Then 2.1, fighting basics, which was built, and 2.1.1, playtest fixes, which never was.

Phase 0 (the ticking grid, movement and the content checker) and milestone 2.1 (fighting basics) were finished. The reports are still in `docs/reports/`, because they are the project's history.

## Why it was superseded

Peter's playtest of milestone 2.1 found grid-and-tick combat unfun. On 2026-12-24 the project changed direction: Epochs is now a single-player-first, third-person 3D desktop game in Godot with GDScript, with optional co-op. Much of the design carries over. The code does not.

## Where the working versions are

The files here were moved with `git mv`, so their history follows them. To see the prototype exactly as it ran, check out a tag in a separate worktree. Never do it on top of the Godot project.

| Tag | Commit | What it holds |
| --- | --- | --- |
| `legacy-browser-grid-tick` | 1002d1a | The working browser prototype through milestone 2.1: 634 tests passing, all content valid |
| `legacy-browser-grid-tick-2.1.1` | 0e6b20e | The above, plus the unbuilt 2.1.1 spec and plan and the playtest decisions in the brief |

To run the tagged version (not this folder): `git worktree add ../epochs-legacy legacy-browser-grid-tick`, then `npm ci` and `npm run dev` inside that worktree.
