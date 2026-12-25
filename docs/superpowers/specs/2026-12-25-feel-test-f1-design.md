# Milestone F.1: Project, camera, movement, look (design)

The rules are in `docs/feel-test-brief.md`, sections 3 to 6 and the F.1 list in section 7. This spec covers how F.1 will be built and the choices it needs. The questions for Peter are marked **(Q)**, each with the default the plan uses. **Approved by Peter on 2026-12-25;** his answers are at the end.

## Engine version

- **(Q1) Godot 4.8 stable** (10 Dec 2026), the standard build (not .NET), with the Forward+ renderer and Jolt physics, as the brief asks ("latest stable 4.x").
  - 4.8 is two weeks old. If GUT or the MCP plugin break on it during the first task, I'll stop and propose 4.7.2 instead of working around it.
- **Where it lives:** the portable Windows executable, outside the repo, for example `C:\tools\godot\`.
  - The commands find it through a `GODOT` environment variable, so nobody's path is hard-coded.
  - Nothing in `game/` depends on where Godot is installed.

## Test framework: GUT

**Recommendation: GUT (Godot Unit Test) 9.x**, vendored into `game/addons/gut/`.

- **Headless by design.** Tests run with `godot --headless --path game -s addons/gut/gut_cmdln.gd`. The command exits 0 when every test passes and 1 when any fails. That's exactly what a command line and a later CI job need.
- **gdUnit4 is less reliable headless.** Its released 6.x line refuses headless runs unless given `--ignoreHeadlessMode` (it exits with code 103). Its 7.x line is headless by default, but it's newer and more moving parts. Its advantage is a richer scene runner, but F.1 tests rules, not scenes.
- **Plain GDScript, one addon folder,** no editor plugin needed to run, and no C# or .NET.
- **The catch:** GUT versions follow Godot minor versions. Neither GUT's compatibility table nor its store page names 4.8 yet, but projects report GUT 9.7.1 passing on 4.8 stable.
  - So the first build step proves it: a test that passes and a test that fails on purpose, checking the exit codes 0 and 1. Then the failing test is removed.
  - If GUT doesn't work on 4.8, I'll fall back to gdUnit4 7.x and say so in the report.
- **Input-driven tests** don't work headless in either framework, because Godot doesn't deliver input events there. That matches the brief: test the rules, judge the feel by playing.

## Editor connection: Godot AI (MCP)

**Recommendation: Godot AI** (`hi-godot/godot-ai`, MIT license), with **no installation until Peter says yes.**

- **Why this one:**
  - **It's the best-maintained by a wide margin.** Its latest release came out on 15 Dec 2026, there were commits on 19 Dec, it has about 4,300 GitHub stars and only 19 open issues, and it supports Godot 4.7 and later.
  - **It works on Windows.**
  - **It has 46 tools** for inspecting the project, editing scenes and nodes inside the running editor, running the game, and reading screenshots, logs and test results. Screenshots and the run log matter most for F.1: they let me check that the camera, outlines and arena look right before you play.
- **What it costs:**
  - **One extra dependency:** `uv`, the Python tool runner. Its MCP server is a small Python program.
  - **It listens only on your own machine.** It uses local ports 8642 (HTTP) and 9500 (the editor's WebSocket).
  - **Its telemetry is on by default.** I'd turn it off in its settings.
  - **Pinned version: 4.6.2** (15 Dec 2026). GitHub and the Asset Store both list it as stable. (An earlier draft said the store marked it unstable. That was a misreading of the page.)
  - **Like every editor plugin, it can run project code.** That's the point of it, but it means installing it is a trust decision.
  - **Its scene edits go through the editor's undo system,** according to its architecture document.
- **Alternatives I looked at:**
  - **Godot MCP Toolkit** (NPGameDev) has more tools, but needs Node 22, and its last commit was 11 Nov.
  - **Godot MCP Native** (Cynnar) has no dependencies, but has only one early release, little activity, and no access token.
  - **godot-mcp** (rackrot) refuses to set up on Windows.
- **(Q2) Install Godot AI?** *Default:* yes, with telemetry off and pinned to a stable release.
  - *If not:* scenes stay small, structure lives in GDScript where it can (for example, building the arena's grey boxes from a script), any `.tscn` file I edit by hand is checked by opening it headless with no errors, and screenshots come from a debug key that saves the screen to a file.
  - Either way, the plan works.

## Layout

```
game/
  project.godot            Forward+, Jolt, input map, main scene
  .gitignore               .godot/, *.tmp, export output
  CREDITS.md               every outside asset: source, author, license
  addons/gut/              the test framework (vendored)
  tuning/feel_tuning.gd    class FeelTuning (Resource): every feel number
  tuning/feel.tres         the values
  rules/                   plain scripts with no nodes: movement, sidestep, camera maths
  actors/player/           player.tscn, player.gd, the animation setup
  camera/                  camera_rig.tscn, camera_rig.gd
  arena/                   arena.tscn, arena_builder.gd
  ui/                      debug_panel.tscn, debug_panel.gd
  look/                    toon.gdshader, outline.gdshader, materials
  assets/characters/       the placeholder character (.glb) and its animations
  tests/                   GUT tests: test_*.gd
```

- **The root `.gitignore`** keeps its old entries, since `legacy/` still needs them.
- **Git LFS:** not yet. A CC0 character with its animations is a few megabytes. I'll propose LFS before anything gets large.

## Rules kept apart from nodes

Nodes read input and draw. The rules are plain `RefCounted` scripts that take numbers in and give numbers back, so GUT can test them without a scene.

- **`MovementRules`:**
  - turns WASD into a world direction relative to the camera's yaw;
  - speeds up and slows down toward the target velocity at the tuned acceleration and deceleration;
  - turns the character toward its move direction at the tuned turn rate.
- **`Sidestep`:** a small state machine: ready, then stepping, then recovering, then ready.
  - A sidestep goes in the current move direction, or backwards from the facing direction when standing still (builder's call).
  - It covers the tuned distance in the tuned time.
  - During recovery, pressing Space does nothing.
  - **No invincibility:** there is no "invulnerable" state anywhere, so F.2's hits will land during a sidestep.
  - No stamina anywhere.
  - **How it looks (Peter, 2026-12-25):** the run animation plus a quick procedural lean into the step direction, so it doesn't look like sliding. No roll clip. `Sidestep` works out how much to lean and the player tilts the character model.
- **`CameraMath`:**
  - clamps the pitch;
  - smooths the follow;
  - adjusts the distance with the mouse wheel between the tuned limits.

## The tuning file and debug panel

- **`FeelTuning`** is a `Resource` script, and every feel number is an `@export` on it, with a range.
  - **Movement:** move speed (see Q4), acceleration, deceleration, turn rate and the walk-to-run blend point.
  - **Sidestep:** distance, duration, recovery, lean angle, and the lean's in and out times.
  - **Camera:** mouse sensitivity, pitch limits, follow smoothing, default, minimum and maximum distance, and the collision margin.
  - F.2 and F.3 add their own numbers to the same file.
- **Nothing that changes feel is hard-coded.** Code reads `feel.tres` through a single loader.
- **The F1 panel** builds one row per exported property from the property list (a slider plus a number), so a new tuning value appears without any panel code.
  - It also shows FPS, "Reset to file" and "Save to feel.tres".
  - While it's open, the mouse is released.
- **F5** resets the arena: the player goes back to the start, facing the default direction.

## Camera

- **A rig:**
  - a yaw pivot that follows the player, smoothed;
  - a pitch pivot;
  - a `SpringArm3D` with a small sphere shape that ignores the player's own body, and the camera at its end.
- **Collision:** the spring arm pulls the camera in front of walls, pillars, the ledge and the ramp, so it never clips into them. When the wall is gone, the camera eases back out instead of snapping.
- **Mouse:**
  - The mouse is captured while playing; Esc releases it and a click captures it again (builder's call).
  - The wheel changes the distance.
- **Lock-on is F.2**, but the rig is built so a target can steer its yaw later.

## Movement and character

- The player is a `CharacterBody3D` with a capsule. Gravity and floor snapping keep it on the ramp and let it step off the ledge.
- **The placeholder character** goes through an `AnimationTree`: a 1D blend from idle to walk to run, driven by the actual ground speed, so the feet match the movement. F.1 only uses idle and movement.
- **(Q3) Which character:**
  - *Default:* Quaternius's CC0 **Universal Base Characters** with the **Universal Animation Library**, if it includes the brief's list: idle, walk and run, light and heavy attack, block, hit reaction and death.
  - *Fallback:* Kenney's CC0 animated characters.
  - Downloading needs your yes, for each file. Or you download it and I'll say exactly what to get and where to put it.
  - `CREDITS.md` records the source, the author and the license.

## Speed modifier

- **Speed is always `base speed x modifier`,** worked out in one place, `MovementRules.effective_speed(base, modifier)`. The base is in `feel.tres`. The modifier is a value on the player, 1.0 by default.
- **The F1 panel has a modifier slider, 0.5x to 1.5x.** It's a test control, so it isn't saved to `feel.tres`, and F5 leaves it alone.
- **What must still look right from 0.5x to 1.5x:**
  - **Animation:** the blend follows the actual ground speed, and the playback rate is matched to it, so the feet don't slide.
  - **Acceleration and deceleration** scale with the modifier, so getting up to speed takes the same time at any modifier (builder's call).
  - **Camera:** the follow keeps up at 1.5x without the character drifting away from the centre.
- **The sidestep doesn't scale** with the modifier (builder's call). It keeps its own distance and duration.

## Arena

- **About 40 m across:**
  - a floor;
  - four outer walls;
  - one long wall inside the arena;
  - a few pillars;
  - a ramp up to a raised ledge (about 2 m) that you can walk off.
- **All grey boxes** (`CSGBox3D` or `MeshInstance3D` with box collisions), built in one small scene.
- **One directional light** plus an ambient light. No shadows to tune yet.

## Look

- **The toon shader** is a spatial shader with a custom `light()` function that steps the light into three bands, with the band edges in a material parameter. It's used on the character and the arena.
- **The outlines** use an inverted hull: a second material pass that pushes vertices out along the normal and culls front faces, with the thickness as a parameter.
  - This is the simplest outline that works in Forward+.
  - If it shows gaps on the boxes' hard edges, I'll say so in the report and propose an edge-detection post-process for later.
- **Colours** are flat greys, with the character in a contrasting tone. The goal is to show the direction can be achieved, not to make it pretty.

## Checks

- **GUT tests for the rules:**
  - the camera-relative direction for each WASD combination at several camera yaws;
  - acceleration and deceleration reaching and holding the target speed;
  - the turn rate;
  - the effective speed, and the same time to reach it, at 0.5x, 1x and 1.5x;
  - the sidestep's distance, duration, recovery, ignored presses and lack of invincibility;
  - the camera's pitch clamp and distance limits.
- **Tuning tests:** `feel.tres` loads, and every value is inside its range.
- **Scene smoke tests:** every `.tscn` loads and instantiates headless with no errors.
- **By hand (me, then Peter):** run the game, walk the arena, go up the ramp and off the ledge, push the camera into each wall and pillar, sidestep, open F1 and change values live, and press F5.

## Builder's calls (to confirm in the report)

1. Godot is found through the `GODOT` environment variable. It isn't in the repo.
2. A sidestep while standing still goes backwards from the facing direction.
3. The mouse is captured while playing; Esc releases it and a click recaptures it. F1 also releases it.
4. The F1 panel is built from the tuning file's property list, so it never needs updating by hand.
5. Outlines use an inverted hull for F.1.

## Peter's answers (2026-12-25)

These settle the **(Q)** items above. The builder's calls are all approved.

- **Q1:** Godot 4.8, falling back to 4.7.2 only if the tools break.
- **Q2:** Install Godot AI, pinned to a stable release, with telemetry off and local only. The report names the exact version.
- **Q3 and downloads:** Claude fetches everything, from official sources only, and asks for Peter's yes before each download. Checksums are verified wherever they're published. The report names each source and version.
- **Q4:** One move speed, with gentle acceleration, blending idle to walk to run by speed. No sprint key. It starts around 5 to 6 m/s and is tuned by feel. The report records the speed that felt right, because it will be used to resize the world.
- **Added: movement speed is a base speed times a modifier,** never a fixed number, because stats, items, buffs and slows will change it later. See "Speed modifier". None of those are built now.
