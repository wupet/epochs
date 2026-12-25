# Milestone F.1: Project, camera, movement, look

Built on the branch `feel-test-f1`, 2026-12-25. Not merged: it's waiting for Peter's playtest.

## How to run it

Paste this into PowerShell:

```
C:\tools\godot\Godot_v4.8-stable_win64.exe --path C:\epochs\game
```

To quit, close the window. Press Esc first if the mouse is captured.

| Control | Does |
| --- | --- |
| WASD | Run, relative to the camera |
| Mouse, wheel | Turn the camera, zoom |
| Space | Sidestep: towards the keys held, or backwards if none |
| F1 | Tuning panel. The mouse is freed and WASD still works. |
| F5 | Back to the start |
| Esc, then a click | Free the mouse, then capture it again |

**Tuning:** drag any slider and it applies straight away. Changed values turn orange. "Save to feel.tres" keeps them; quitting without saving loses them, with no warning. "Reset to file" undoes everything since the last save.

## What to try, and what to judge

1. **Running.** Start, stop and turn sharply. Is it too stiff or too floaty? (Acceleration, Deceleration, Turn speed)
2. **Move speed.** Find the number that feels right, save it and tell me. **We'll use it to resize the world.** It starts at 5.5 m/s.
3. **The speed modifier,** at the top of the panel. Run at 0.5x, 1x and 1.5x. Do the legs, the speeding up and the camera still look right?
4. **Sidestep.** Is it quick and sharp? Does the lean look like a step or a slide? Is the recovery the right length?
5. **The camera.** Back into walls and pillars, circle the inner wall, go up the ramp and walk off the ledge. Does it ever clip, jump or make you lose the character?
6. **Mouse feel,** which only you can judge: speed, smoothness and direction. Also press Esc, click back in, and alt-tab away and back.
7. **The look,** in motion: outlines, shadow bands, and how readable the character is.

## What was built

- **The project** in `game/`: Godot 4.8, Forward+, Jolt physics, and tests that run from the command line.
- **The arena:** 40 x 40 m, with outer walls, an inner wall, five pillars, and a ramp to a 2 m ledge.
- **Movement:** speed is always a base speed times a modifier. There's one move speed and no sprint key. Animation blends idle to walk to run by actual speed.
- **Sidestep:** the run animation plus a lean, with a recovery and no invincibility.
- **The camera:** orbit, smooth follow, zoom, and collision that keeps it out of walls. The character fades when the camera is very close.
- **The look:** three bands of light with cool shadows, and outlines on the character and the arena.
- **The F1 panel:** a row for every number in the tuning file, plus FPS, ground speed and the 0.5x to 1.5x modifier.

**Checks:** All 173 automated tests pass. I ran the finished build in a real window with a script that ran, sidestepped, changed the modifier, backed into a wall and opened the panel. The speeds were 5.50 m/s at 1x, 8.25 at 1.5x and 2.75 at 0.5x, with full speed reached in about 0.3 s. A reviewer also ran the camera through 13,000 frames of random movement with five extreme tunings, and it was never inside a wall. All of this was driven by scripts, so nobody has yet played it with a real mouse.

## Tuning values

These are starting values, chosen by calculation and screenshots. **What feels right is for the playtest to decide.**

| Value | Starts at |
| --- | --- |
| Move speed | 5.5 m/s |
| Acceleration, deceleration | 18 and 24 m/s² (0.3 s to full speed) |
| Turn speed | 720° a second |
| Sidestep | 2.2 m in 0.22 s, then 0.35 s recovery |
| Sidestep lean | 16°, in over 0.07 s, out over 0.18 s |
| Mouse sensitivity | 0.12° per pixel |
| Camera distance | 4.5 m (zooms from 2 to 8) |
| Field of view | 60° |

**Move speed that felt right:** *to fill in after the playtest.*

**Frame rate:** about 360 FPS in the normal play view at 1600x900 with vsync off, on your Intel Arc graphics. The toon look costs about 6%. In normal play it follows your monitor, so the panel shows about 60.

## What felt off, or may

- **Chaining sidesteps is faster than running:** 7.1 against 5.5 m/s. Space works as a sprint key, though you asked for none. I built it as written. See question 1.
- **Slows weaken running but not the sidestep.** At 0.5x, chaining steps gives 5.5 m/s against 2.75.
- **You rarely see a true sideways step.** The character turns to face where it runs, so a sideways step only shows on a fresh key press. Lock-on in F.2 changes that.
- **Outlines have gaps:** there's no line where boxes meet the floor, or between two visible faces of one box. There's an extra line where the ramp meets the ledge.
- **The body has realistic proportions.** The shading reads as anime, but a real anime look needs a different model later.
- **Shadow edges** are slightly speckled close up.
- **On the ramp** the ground speed drops from 5.5 to 5.17 m/s, because the speed is measured along the slope.
- **With a wall behind you,** the character fills much of the screen and then fades. With your back flat to the wall it disappears completely, almost like first person.

## Where Godot fought me

- **The camera arm** (`SpringArm3D`) only checks for walls on physics steps, has no easing, and ignores its margin setting when given a shape. I worked around all three, partly by sending it an internal Godot signal each frame. That's the piece most likely to break in a Godot update.
- **Built-in transparency** showed the face through the back of the head, so the fade uses a dot pattern instead.
- **Shaders don't compile in headless runs,** so the tests can only check that they're connected. The look has to be checked in a window.
- **Walk and run** drifted out of step when blended, until both were stretched to the same length.
- **What went well:** the animation import, Jolt, smooth motion at any frame rate, and testing whole scenes from the command line.

## Tests: why GUT

I chose GUT over gdUnit4 because it's made to run headless and gives a plain pass or fail exit code. gdUnit4's 6.x line refuses headless runs unless told otherwise. GUT 9.7.1 is officially for Godot 4.7, but it works on 4.8: I checked that a passing test exits 0 and a failing one exits 1. GUT silently skips a test file that doesn't parse, so one of our tests catches that.

## What was downloaded

| What | Version | From | Checksum |
| --- | --- | --- | --- |
| Godot | 4.8 stable | Godot's GitHub releases | Matches the published SHA-512 |
| GUT | 9.7.1 | GitHub, `bitwes/Gut` | None published |
| Godot AI plugin | 4.6.2 | GitHub, `hi-godot/godot-ai` | Matches the SHA-256 GitHub shows |
| Godot AI's server | 4.6.2 | PyPI, through `uv` | Not checked by hand |
| Universal Base Characters [Standard] | Standard | Quaternius on itch.io | None published |
| Universal Animation Library [Standard] | 3.0 | Quaternius on itch.io | None published |
| Universal Animation Library 2 [Standard] | Standard, files dated 2026-06-16 | Quaternius on itch.io | None published |

Only the files F.1 uses are in the repo: one body, its three textures and the first animation library. `game/CREDITS.md` has the authors and licenses.

**Godot AI 4.6.2** is pinned. It listens only on this computer (ports 8642 and 9500) and runs only while the Godot editor is open. Telemetry is off: I started the editor normally and confirmed its server had been told so. It adds one small helper script to the game, which prints a line at launch and sends nothing in an ordinary run.

## Questions for Peter

1. **Should chaining sidesteps be faster than running?** If not, I'd slow you to about half speed during the recovery. A shorter or slower step would also work; a longer recovery alone wouldn't.
2. **Should slows and speed boosts change the sidestep too?** They don't now.
3. **Is it right that Space does nothing in mid-air?**
4. **Should F5 also reset the zoom?** It does now.

## Small calls to confirm

- With no keys held, the sidestep goes backwards.
- Getting up to speed takes the same time at any speed modifier.
- The placeholder is the male body.
- Clicking in the game while the panel is open does nothing; F1 or Esc closes it.
- I made the starting acceleration gentler and the view narrower (70° to 60°) after the final review.

## Animations we have

Two free Quaternius libraries, 43 animations each. Both were tested in Godot 4.8 on the male and female Base Characters.

**Both libraries work on the Base Characters skeleton, with no retargeting.** The skeletons have the same 65 bones, names and hierarchy. All 86 animations found every bone they needed and moved the body, on both characters. I also looked at 13 of the clips rendered on the male body, and they looked right. The other clips in the table are matched by name.

| Need | Status | Clips |
| --- | --- | --- |
| Idle | Have | `Idle`, `Sword_Idle` |
| Walk | Have | `Walk`, `Walk_Formal` |
| Run | Have | `Jog_Fwd`, `Sprint` |
| Sidestep or dodge | **Partly** | No sidestep. `Roll` is a full dodge roll. `Slide_Start`, `Slide` and `Slide_Exit` are a slide. |
| Light attack | Have | `Sword_Regular_A`, `_B` and `_C`, with `_Rec` recoveries for A and B; `Sword_Attack` |
| Heavy attack | Have, as a combo | `Sword_Heavy_Combo` is one 4.3 s clip of several swings, so a single heavy swing has to be cut out of it |
| Block | Have | `Sword_Block` (raises and lowers in one clip, so holding a guard means pausing it), `Idle_Shield` (a looping shield guard) |
| Parry | **Missing** | Nearest: `Shield_OneShot`, a quick raise of the shield arm |
| Block hit | **Missing for a sword** | `Idle_Shield_Break` is the shield version: the guard is knocked back, then returns |
| Hit reaction | Have | `Hit_Chest`, `Hit_Head` |
| Stagger | **Missing** | Nearest: `Idle_Shield_Break` (short, stays standing) and `Hit_Knockback` (thrown onto their back; `LayToIdle` is the get-up) |
| Death | Have | `Death01` |
| Cast or throw | Have | `Spell_Simple_Enter`, `_Idle`, `_Shoot` and `_Exit`; `OverhandThrow` |

**How the gaps are filled (Peter, 2026-12-25).** Nothing was downloaded to fill them.

- **Sidestep (F.1):** the run animation plus a quick procedural lean into the step direction. No roll.
- **For the F.2 spec:**
  - **Parry:** `Shield_OneShot`, sped up.
  - **Sword block hit:** the block pose plus a small procedural jolt.
  - **Stagger:** `Idle_Shield_Break` as the first try.
  - **Heavy attack:** the swing with the clearest windup from `Sword_Heavy_Combo`.
  - The F.2 spec must show stills of the stagger and heavy options.

**Every animation, by name.** Godot drops the `_Loop` ending on import and sets the clip to loop. Those clips are marked with *.

- **Universal Animation Library (43):** A_TPose, Crouch_Fwd*, Crouch_Idle*, Dance*, Death01, Driving*, Fixing_Kneeling, Hit_Chest, Hit_Head, Idle*, Idle_Talking*, Idle_Torch*, Interact, Jog_Fwd*, Jump_Land, Jump*, Jump_Start, PickUp_Table, Pistol_Aim_Down, Pistol_Aim_Neutral, Pistol_Aim_Up, Pistol_Idle*, Pistol_Reload, Pistol_Shoot, Punch_Cross, Punch_Jab, Push*, Roll, Sitting_Enter, Sitting_Exit, Sitting_Idle*, Sitting_Talking*, Spell_Simple_Enter, Spell_Simple_Exit, Spell_Simple_Idle*, Spell_Simple_Shoot, Sprint*, Swim_Fwd*, Swim_Idle*, Sword_Attack, Sword_Idle, Walk_Formal*, Walk*
- **Universal Animation Library 2 (43):** A_TPose, Chest_Open, ClimbUp_1m, Consume, Farm_Harvest, Farm_PlantSeed, Farm_Watering, Hit_Knockback, Idle_FoldArms*, Idle_Lantern*, Idle_No*, Idle_Rail_Call, Idle_Rail*, Idle_Shield_Break, Idle_Shield*, Idle_TalkingPhone*, LayToIdle, Melee_Hook, Melee_Hook_Rec, NinjaJump_Idle*, NinjaJump_Land, NinjaJump_Start, OverhandThrow, Shield_Dash, Shield_OneShot, Slide_Exit, Slide*, Slide_Start, Sword_Block, Sword_Dash, Sword_Heavy_Combo, Sword_Regular_A, Sword_Regular_A_Rec, Sword_Regular_B, Sword_Regular_B_Rec, Sword_Regular_C, Sword_Regular_Combo, TreeChopping*, Walk_Carry*, Yes, Zombie_Idle*, Zombie_Scratch, Zombie_Walk_Fwd*

**A small fault in the Base Characters pack:** the characters point at two texture files the pack doesn't include (`T_Eye_Normal_png.png` and `T_Hair_1_Normal_png.png`). They only add fine surface detail to the eyes and eyebrows, which the toon look doesn't use.
