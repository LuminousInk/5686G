# Afterworld humanoid source references

This source-only map identifies 69 existing model files in the [Afterworld source repository](https://github.com/LuminousInk/Lone-Star---Afterworld/tree/4e8126fa8e5ea0d3c282beb51ff1a11ca612b417/fps/models/bands), pinned to commit `4e8126fa8e5ea0d3c282beb51ff1a11ca612b417`. Faction, band, joint count and original animation metadata are from the [author's export manifest](https://github.com/LuminousInk/Lone-Star---Afterworld/blob/4e8126fa8e5ea0d3c282beb51ff1a11ca612b417/artifacts/frontier/nation-exports.json).

## Import workflow

1. Select one appropriate existing character role and its exact source record in `source-map.json`.
2. Obtain that file from the pinned source revision through an authorized checkout. Verify its byte count, SHA-256 and Git blob SHA-1 before import; do not substitute a same-name file.
3. Keep the original source and rig intact. Stage a Godot 4.6 import in an isolated review checkout, following the existing `mesh_path` and `VisualRoot` orientation contract. Preserve the original actor identity, collider and fallback.
4. Use the original named Watch (4 seconds) and March (1.2 seconds) clips as visual idle and movement candidates. Check actual rig hierarchy, rest transforms, animation playback, floor contact and visual fit. Do not share local bone transforms across incompatible rigs.
5. Review one pilot before considering wider adoption.

Source references are not a runtime change or a distribution license. No binary files are included.
