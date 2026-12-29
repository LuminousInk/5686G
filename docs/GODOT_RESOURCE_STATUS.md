# Godot resources — runtime integration
Current engine pin: Godot 4.6.3. Use the existing systems rather than importing competing templates wholesale.

| Resource | Current runtime use |
|---|---|
| Active Ragdoll 0.5.0 | Humanoid reactions and ragdoll lifecycle |
| Dialogue Manager 3.10.4 | Story conversation parser |
| Godot Catenary (MIT) | Power-grid wires |
| Limbo Console 0.9.0 | Development console (debug builds only) |
| LimboAI 1.7.1 | Enemy state machine |
| Phantom Camera 0.12.1.1 | Conversation camera |
| Proton Scatter 4.2.0 | Highway placement/exclusion path mask |
| Road Generator 0.9.5 | RoadLane-based highway geometry |
| Sky3D 2.1 | Corridor sky/daylight |
| SpatialAudio3D (MIT) | Existing spatial audio hooks |
| Terrain3D 1.1.0 | Terrain streaming/caliche surface |

All eleven have actual call sites in the game, not just installed plugin folders. Native source and renderer CI must remain green; Linux is validated, actual Windows device startup and full browser travel/persistence are separate checks.

## Selected COGITO 1.2.0 components
[Creator's COGITO documentation and MIT license](https://cogito.readthedocs.io/en/stable/about.html). Source-exact MIT `src/gameplay/cogito/ui_progress_wheel.gd` carries the license beside it. The adapter uses the game's existing real reload animation progress, no new gameplay rules. Native isolated acceptance 8/8: accepted existing reload, unchanged ammo transfer, measured 320×568 and 390×844 fit, pause and completion. Upstream file SHA-256 c0a1b595bef7d678f8d49f16e86994386c3f1ee312b121b1aa75158af949f961. Canonical combined proof is part of integration verification.

[Quaternius Universal Animation Library](https://quaternius.com/packs/universalanimationlibrary.html) (CC0) is the animation donor in COGITO: 46 named clips including A-pose. Donor itself is imported and tested in isolated Godot 4.6.3. Retarget only against compatible mapped humanoid rigs with actual weighted-pose and contact checks; don't replace Fallout character art with the donor mannequin. The current complete NPC animation coverage is not verified.

## Additional selected tools
- Demo Recorder v0.2.1 (MIT, source commit e2a342167bdf783df47413f49b0c05707df20c40): exact source in `tools/qa/demo_recorder/vendor/`; optional disposable-clone staging utility. Native synthetic capture/replay 48/48, not a retail add-on.
- Andicraft full-body IK example (CC0): Godot 4.6.3 built-in skeletal modifiers; verified isolated target, no editor plug-in needed. Use only with a compatible authorized rig.
- Mobile Web full-screen: run `python tools/beta/add_fullscreen.py input/index.html output/index.html` after a Godot Web export, keeping the same sibling assets. Actual browser enter/exit verified in Campaign V3. It is an HTML-shell patch, not a PCK feature.

Private visual assets use the existing owner-only archive handoffs. A source binding does not mean the referenced model file has arrived; do not add arbitrary empty or duplicated assets to make counts look larger.
