# Milestone F.1: Project, camera, movement, look

*(Draft. The animation section is finished; the rest is written when the build is done.)*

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
