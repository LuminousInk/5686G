# Gameplay reconciliation R012 — isolated review

Supersedes R011 and all previous cumulative patches. Apply **only** R012 to the same pristine canonical base as R011; do not stack it with the blocked-exit, travel-cancellation or F8 follow-ons. Confirm a fresh canonical/owner base before adoption. No main or owner branch changes.

Added since R011:

- Blocked vehicle exit feedback: actual input obstruction baseline 8/9, fixed 9/9, no clearance/state effect; normal retry works.
- Travel cancellation by direct touch or mouse: actual beta desk baseline 5/7, final 17/17. Shared visible/hit geometry, actual 390×844 logical fallback ≥160×44, existing Escape and returning-state denial retained. Physical phone and render not tested.
- Live F8 panel input isolation: baseline 7/9, final 9/9. Actual live modal revokes gameplay input and clears the preexisting queued click; no virtual attack occurred in the witness, no gameplay characteristics/resources altered; fresh input resumes normally after close.

Exact cumulative patch SHA-256 `58e9921f9d70924eeca06e47ae788e6b0dd4f7b52fb464e4ad6460c5604dee30`. 24/24 resulting text-file bytes matched the intended combined candidate after pristine reverse/apply and clean patch check. Actual isolated Godot 4.6.0 schema check, UV validation, headless import, full native 174/174 and strict RPG/save passed. One ObjectDB exit-cleanup warning persisted; no SCRIPT ERROR or ERROR: lines. No graphical proof or rendered budget update, no claim of device testing or release adoption. No source assets or binaries committed. Preserve a green canonical rollback, and run real supported renderer/verify before integration.
