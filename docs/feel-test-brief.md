# Epochs — Feel Test Brief (Godot)

**Status:** Approved by Peter and Claude (creative directors). Supersedes everything in `legacy/`.
**Source of truth for design:** the Epochs design doc in Claude Docs. This brief pulls in only what the feel test needs.

## 1. Why this exists

The first combat playtest (grid and ticks, browser, top-down) worked but wasn't fun. Epochs is now a **single-player-first, third-person 3D desktop game** in a stylized, low-detail anime look, built in **Godot with GDScript**.

Before we build any world, we need to answer one question cheaply:

> **Does moving and fighting feel good?**

The feel test is one small arena, one character, one enemy type, a training dummy, and two abilities. Nothing else. If it doesn't feel good, we fix it here, before anything is built on top of it. The first week also works as an **engine trial**: if Godot fights us on something fundamental, say so early.

## 2. What success looks like (the gate)

Peter plays it and judges. The test passes when:

- Hits feel heavy and satisfying. You can tell a hit landed with your eyes closed (sound) and with the sound off (hit-stop, flinch).
- The camera never fights you, including near walls and during lock-on.
- You can read the enemy. Most attacks can be avoided by walking or sidestepping once you understand them, without fast reflexes.
- Committing to a swing feels like a real decision, not a frustration.
- A parry feels hard to land and great when it lands.
- Misclicks and "I didn't mean to do that" moments are rare.
- It's fun to fight the bandit five times in a row.

## 3. Design rules for the feel test

These come straight from the design doc. Don't change them without asking.

**Movement**
- WASD moves relative to the camera; the mouse orbits the camera. The character turns toward where it moves and attacks.
- Getting hit from behind is never a special weakness for the player.
- **Sidestep:** a short, quick step in the movement direction. **No invincibility frames.** It has a brief recovery so it can't be spammed.
- **No stamina anywhere.**

**Fighting**
- **Swings commit.** Once a swing starts, it plays to the end. Light swings commit briefly, heavy swings longer.
- **Every hit lands with weight:** hit-stop (a brief freeze on contact), a hit sound, the target flinching, and a small camera kick on heavy hits.
- **Soft lock-on by default:** swings snap toward the enemy nearest your aim, within a limited angle. **Hard lock** can be toggled for duels.
- **Guard** blocks part of a hit. A **timed guard parries**: tight window, big payoff (the attacker's balance breaks at once, opening them up for a heavy critical counter).
- **Balance on both sides.** Hits fill a balance meter. A full meter breaks balance: a stagger that opens the target up. Blocked hits fill the **player's** balance, and a full meter breaks their guard. This is what stops guarding from beating everything. Balance drains back down when not being hit.
- **No random misses.** If a hitbox connects, it hits.
- Fighting should be **noticeably easier and more forgiving than Elden Ring**. Permadeath exists in the full game, so fights lean on stats, preparation, and counterplay, not just memorizing attacks.

**Enemies**
- Intent shows through **body language**: exaggerated, simple windups. **Big attacks also mark the ground** (a decal showing the area, appearing at the start of the windup).
- Tells are mostly honest. **Delayed attacks and feints exist.**
- Enemies track the player only a little once a swing's windup has started, so moving away works.
- **Nothing in the player's league kills them in one hit.** Tune the bandit so no single attack takes more than about 40% of the player's health.

## 4. Technical setup

- **Godot:** latest stable 4.x (4.7.1 or newer). Forward+ renderer. Jolt physics (the default for 3D).
- **Language:** GDScript with static typing everywhere (`var speed: float = 5.0`, typed function signatures).
- **Project location:** `game/` at the repo root. The root keeps `docs/`, `legacy/`, `README.md`, and `CLAUDE.md`.
- **Tests:** pick one of GUT or gdUnit4, whichever runs headless most reliably on the current Godot version, and explain the choice in the F.1 report. Tests must run from the command line.
- **Editor connection:** evaluate one well-maintained MCP plugin that lets you drive the Godot editor, so scenes are changed through Godot's own APIs instead of raw text edits of `.tscn` files. Recommend one in the F.1 spec, with your reasoning. **Ask Peter before installing it.** If none works well, hand-editing scene text is acceptable, but keep scenes small and check they open cleanly.
- **Git:** a proper Godot `.gitignore` (`.godot/` and so on). If binary assets get large, propose Git LFS before adding it.
- **Separate rules from nodes.** Combat rules (damage, balance, parry timing, commit and recovery states) live in plain, testable scripts or Resources. Nodes call into them. Test the rules; judge the feel by playing.
- **One tuning file.** Every feel number lives in one Resource (`game/tuning/feel.tres` or similar). Examples: walk speed, sidestep distance and recovery, swing timings, hit-stop length, parry window, balance thresholds, lock-on angle and strength, camera distance and sensitivity, enemy windup lengths. A debug panel (toggled with F1) edits these live while playing.

## 5. Art and look

- **Placeholder character:** a free, CC0-licensed animated humanoid with at least idle, walk/run, light attack, heavy attack, block, hit reaction, and death animations. Quaternius and Kenney are good places to look. Record the source and license in `game/CREDITS.md`. If you can't download it yourself, tell Peter exactly what to download and where to put it.
- Everything else is **grey boxes**.
- **First pass at the look:** a toon (cel) shader with two or three light bands, plus outlines. It doesn't need to be pretty yet, only to show the direction is achievable. The target is stylized and low-detail, with an anime feel, never realistic.

## 6. Controls (defaults, all rebindable)

| Action | Default |
| --- | --- |
| Move | WASD |
| Camera | Mouse |
| Light swing | Left mouse, tap |
| Heavy swing | Left mouse, hold |
| Guard / parry | Right mouse (hold to guard; press just before a hit to parry) |
| Jump | Space |
| Sidestep | Left Shift |
| Hard lock toggle | Middle mouse or Tab |
| Abilities | 1 and 2 |
| Debug panel | F1 |
| Reset arena | F5 |

## 7. Milestones

Work on one branch per milestone (`feel-test-f1` and so on). For each milestone: write a short spec and plan, wait for Peter's approval, build, then report and **stop for a playtest**.

### F.1: Project, camera, movement, look
- Godot project in `game/`, test runner working headless, `.gitignore`, `CREDITS.md`.
- Update `CLAUDE.md` with the new stack, layout, commands, and the rules in section 4.
- A grey-box arena about 40 m across, with a ramp, a raised ledge, a few pillars, and a wall, to test the camera and height.
- Third-person camera: mouse orbit, smooth follow, collision so it never clips into walls or pillars, adjustable distance.
- WASD movement relative to the camera, turning, a little acceleration so it doesn't feel floaty or stiff.
- Sidestep with recovery and no invincibility.
- The placeholder character animated for idle and movement.
- Toon shader and outlines on the character and the arena.
- The F1 debug panel with live tuning and an FPS counter.

### F.2: Swinging, hitting, guarding
- Light and heavy swings that commit, with hitboxes active only during the swing's active frames.
- Hit-stop, placeholder hit sounds, flinch, camera kick on heavy hits.
- Soft lock-on and hard lock toggle.
- Guard, parry (start the window at about 0.2 seconds and tune it), balance meters on both sides, guard break.
- Port the damage formula from `legacy/browser-prototype/packages/shared/src/damage.ts` to GDScript, with its 32 test cases from `damage.test.ts` as acceptance tests. Port the health formula from `character.ts` (30 + 5 per level + 3 per Vigor) with its relevant tests. Use a seedable random-number wrapper for the ±10% spread, so we can make it deterministic later.
- A training dummy that shows damage numbers and its balance meter.
- Health and balance bars for the player and target.
- Death resets the arena instantly. This is a feel test, so there's no permadeath here.

### F.3: The bandit and two abilities
- **One enemy, a bandit swordsman**, with:
  - a quick jab with a small tell, punishable with a short recovery;
  - an overhead with a big, readable windup;
  - a wide sweeping heavy that marks the ground;
  - a delayed overhead that pauses at the top before coming down (the feint).
- Simple AI: approach, keep spacing, sometimes circle, pick attacks by distance, leave real openings after its bigger attacks. Light hits don't interrupt its heavy attacks; balance breaks do.
- A spawn option for **two bandits at once**, to test spacing and lock-on switching.
- **Two abilities with cooldowns:**
  - **Lunge:** a forward dash that ends in a strike. It tests movement abilities and closing distance.
  - **Firebolt:** an aimed projectile. It tests aiming in third person and how a caster ability feels.
- A short playtest checklist at the end of the report, so Peter knows what to try and what to judge.

## 8. Out of scope

World generation, terrain, multiplayer, inventory, classes and attributes beyond what the formulas need, saving, menus beyond the debug panel, real sound design, real art, and porting anything else from `legacy/`.

## 9. Working rules

- Never edit anything in `legacy/`. Read it freely.
- Ask before adding any plugin, addon, or dependency.
- Small, clear commits. Don't merge to main without Peter's approval.
- Feel numbers go in the tuning file, never hard-coded.
- If a design rule here turns out to feel bad in practice, build it as written, then raise it in the report with what you'd change. Don't quietly change it.
- **Report format per milestone:** what was built; how to run it and what to try; the tuning values you settled on; what felt off; anything about Godot that fought you; open questions.
