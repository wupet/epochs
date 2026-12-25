# Credits

Every outside asset, tool or addon that ships in `game/`.

| Asset | Version | Author | Source | License |
| --- | --- | --- | --- | --- |
| GUT (Godot Unit Test), `addons/gut/` | 9.7.1 | Tom "Butch" Wesley (bitwes) | https://github.com/bitwes/Gut | MIT |
| Godot AI (editor plugin and game helper), `addons/godot_ai/` | 4.6.2 | Godot AI contributors | https://github.com/hi-godot/godot-ai | MIT |
| Universal Base Characters [Standard], `assets/characters/Superhero_Male_FullBody.*` and the three `T_*.png` textures | Standard edition, files dated 2025-12 | Quaternius | https://quaternius.itch.io/universal-base-characters | CC0 1.0 |
| Universal Animation Library [Standard], `assets/characters/UAL1_Standard.glb` | 3.0 | Quaternius | https://quaternius.itch.io/universal-animation-library | CC0 1.0 |

## Made for this project

- The sounds in `assets/sounds/` (footsteps, landing, jump, scuff) are not outside assets. They were made for this project by the script `tools/make_sounds.gd`, from nothing but maths. Running it again gives the same files.

## Changes to outside assets

- `Superhero_Male_FullBody.gltf`: the normal and roughness texture references are removed. The toon look needs only the base colour, and the file named two normal maps (`T_Eye_Normal_png.png`, `T_Hair_1_Normal_png.png`) that the pack doesn't include. Nothing else in the model is changed.
