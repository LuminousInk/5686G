# Original humanoid FBX motion resource — source-only native diagnostic
Creator Dennis Jensen / Imaginative Ones: [Motion & Combat Animation Pack](https://imaginativeones.com/free-animations-assets-for-games.html). Independently authored keyframed motions, original Maya and FBX; published creator page permits free commercial use under CC BY-SA, but version is unstated and included README says royalty-free without supplying full terms. Attribution and share-alike compliance must be resolved before distributing adaptations. No asset bytes, animation keys or source mesh committed.

Official normal free ZIP acquired: 32,047,008 bytes, SHA-256 `1e62484414a74e126c3986a4bd76e8916e5f381f26c4a8cd47fab3112b2bac0e`, all ZIP CRCs verified. Contains 30 FBX files (29 actual animations and one base), 153 named source limb nodes. Native Godot 4.6 FBXDocument imported base, Idle and Walk: 154 bones including root, 13,436 triangles, mapped semantic body chain, actual source rest hierarchy exact between three files. All weighted geometry finite. Original archive unchanged. No texture closure, target retarget or actual surface-contact approval.

Important native finding: Godot preserves nonzero original keyframe timeline offsets. Idle active window 14.6667–17.6667 sec (3 sec); Walk active window 1.0–2.2 sec (1.2 sec). Do not treat total Animation.length as active clip duration; measure the actual bounded track range before proposing a new project-use clip. No keyframes changed or export generated.

| Source | Samples | Root translation | Weighted global floor range | Peak weighted movement |
|---|---:|---|---|---:|
| Idle | 91 | 0 | .00092–.00160 m | .07848 m |
| Walk | 37 | 0 | −.01086–.01317 m | .87009 m |

Native source R002 diagnostic passed. Walk body-contact, foot planting, visual quality, target retarget and source license version remain HOLD; do not adopt blindly. Native log SHA-256 `14cd9a6c395f0a2e55973480356e6e12ff13d96c7dd02fe77225ebc10f5f5e12`. No claim of original Fallout animation, music or model.

Additional [Anderson Rohr Talking & Interacting pack](https://andersonrohr.gumroad.com/l/mocap_pack3) verified creator offer free at $0, 17 motions; checkout requires email, no file acquired. Keep reference only.