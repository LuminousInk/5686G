# QuadShell private robot scenario R002

Independent author Quaternius Sci-Fi Essentials Standard CC0 source, not a Fallout robot. User's private 50-minute demo support; no canonical owner changes, no source binary Git. Exact original source and external texture byte checks in script. Lossless self-contained GLB packaging of glTF buffer plus 3 original PNGs (no source mesh or motion modification), 5,141,816 bytes SHA256 4c05d8e3ac96bd42510dc592b1661211127564cf0fd5b36ba486c407ef652e20; original glTF SHA fb441f91a21d05faab2b8570f379cd7a4169fa53cb680c158cd9e09408868670. Source packing is required for direct native texture loading; original assets remain unchanged. Prior externally linked texture attempt had resource errors; R002 embedded originals verified texture bindings and clean log.

Against the actual private R8 base only, a temporary existing security_bot actor retained original profile/HP/state; exact creator Walk, Run, Attack, Hit, TurnOff and cleanup verified. Static Fallout fan robots remain animation/fit HOLD. Death alignment -0.055m visual HOLD. This is not production or phone verification.

Actual Godot 4.6 proof output:

```text
Godot Engine v4.6.stable.official.89cea1439 - https://godotengine.org

PASS exact private original QuadShell SHA
PASS exact original dependency Enemy_QuadShell.bin
PASS exact original dependency T_Enemies_Normal.png
PASS exact original dependency T_Enemies_BaseColor_png.png
PASS exact original dependency T_Enemies_ORM.png
PASS exact losslessly packed original GLB
PASS native direct original GLB with embedded images
PASS exact source single rig/player/two meshes
PASS exact 28 original joints
PASS source embedded material textures bound
PASS exact 7494 source triangles
PASS actual native CPU weighted source groups
PASS native rest bounds match raw source within 1mm preview
PASS source authored Idle
PASS exact source duration Idle
QUADSHELL_NATIVE_CLIP_BOUNDS Idle [P: (-1.007469, -0.003398, -0.982664), S: (2.014937, 1.33089, 1.965907)]
PASS source authored Walk
PASS exact source duration Walk
QUADSHELL_NATIVE_CLIP_BOUNDS Walk [P: (-1.010211, -0.017442, -1.210762), S: (2.020324, 1.359287, 2.572396)]
PASS source authored Run
PASS exact source duration Run
QUADSHELL_NATIVE_CLIP_BOUNDS Run [P: (-1.011412, -0.018427, -1.211182), S: (2.021683, 1.368297, 2.57285)]
PASS source authored Hit
PASS exact source duration Hit
PASS source one-shot Hit
QUADSHELL_NATIVE_CLIP_BOUNDS Hit [P: (-1.023178, -0.005052, -0.994928), S: (2.042528, 1.413917, 2.014657)]
PASS source authored Attack
PASS exact source duration Attack
PASS source one-shot Attack
QUADSHELL_NATIVE_CLIP_BOUNDS Attack [P: (-1.024089, -0.010495, -0.991467), S: (2.046309, 1.423056, 2.063292)]
PASS source authored TurnOff
PASS exact source duration TurnOff
PASS source one-shot TurnOff
QUADSHELL_NATIVE_CLIP_BOUNDS TurnOff [P: (-1.01923, -0.128188, -1.296466), S: (2.038461, 1.45568, 2.346845)]
PASS private QuadShell collider calibration envelope
PASS source live idle/walk/run floor contact plausibility
QUADSHELL_POST_DEATH_VISUAL_HOLD source floor displacement=-0.0548807606101
QUADSHELL_PRIVATE_CALIBRATION {"box_center":"(0.000467, 0.357747, -0.037621)","box_size":"(1.023154, 0.715494, 1.286425)","death_floor":-0.0548807606101036,"idle_walk_floor_range":0.00921201705932617,"not_canonical":true,"preview_floor_shift":0.00921332836151123,"scale":0.5,"source_live_max":"(1.02222, 1.412561, 1.361668)","source_live_min":"(-1.024089, -0.018427, -1.211182)"}
ROCKETBOX_ACTUAL_MOUNT_IDLE_PASS RocketboxExisting bones=81
ROCKETBOX_ACTUAL_MOUNT_IDLE_PASS RocketboxExisting bones=80
PASS actual private authored patrol walk through existing Rig
PASS existing fictional security_bot HP/profile unchanged
PASS existing patrol visual source Walk
PASS existing source run transition
PASS existing virtual bot event drives original Attack
PASS unchanged existing event interval
PASS existing nonfatal event drives original Hit
PASS actual existing defeat drives original TurnOff
PASS existing cleanup after authored death
QUADSHELL_PRIVATE_RESULT passed=39 failed=0
```
