# Audio / HUD / skills — planned contracts

Integration draft for exact repository base 493f4a87133ff95d286ec2c4a47dfb47f3f9fbf9. No runtime gameplay or renderer changes are included. HUD wireframes describe planned behavior, not a live feature. The audio slots are unresolved; no sounds, music, binaries, paid services or external assets are included. Actual asset license/provenance must be reviewed before selecting and adding media. The strict manifest schema allows only unresolved slots, and must be deliberately revised before accepting selected audio.

## Validation
- From project root run `python -B tools/check_audio_hud_skills.py` for source-only lane checks and negative schema regression cases.
- Run `python tools/validate.py` after the exact-path schema adapter has been integrated; this checks the project's registered content. Do not claim engine, HUD, playable or audio output testing from these checks.

The four original workflow instructions cite actual upstream MIT-licensed skill documents and Godot 4.6 reference docs. Sources and license terms were inspected 2026-12-26. No upstream implementations or assets are included.
