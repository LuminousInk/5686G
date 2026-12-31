# Owner First Watch desktop export: exact Afterstorm source closure

The ordinary desktop First Watch power line uses the actual public original
breaker resources and Grid7 nonmusic audio. Godot 4.6.3 retains the imported
resources in an exported PCK, but removes the 17 original GLTF/PNG/OGG source
files even when explicitly included. The exact runtime source checks therefore
need a stage-only archive of only those verified originals. Raw source projects
do not need this step.

After preparing your disposable owner desktop Godot project stage and writing
its actual export preset (Windows Desktop, Linux or macOS, custom feature
owner_first_watch, existing *.bin or exact closure file include), run from the
source repository:

    python tools/stage_afterstorm_public_closure.py /path/to/owner-stage --preset "Owner Windows"

Use your actual preset name. Then import/export the staged project normally.
The helper writes only the deterministic public archive
afterstorm/public_source_closure.bin in that stage: 17 entries, 24,270,156 bytes,
exact SHA-256 81a85afdd3b46fd10e50f5920b01cc102e21b2e1684d780fe8cb36d8c3371097.
It refuses altered/missing original public inputs, non-owner/native-desktop
presets and repository output. Do not commit or copy this generated archive into
unrelated builds. No private resources are read or packaged by this helper.

Verify the builder against the existing exact public repository sources:

    python tools/test_stage_afterstorm_public_closure.py

The strict owner service path still reads its original direct files only.
Ordinary partial desktop runtime checks exact archive bytes and member names
before opening, verifies each original source byte/hash and the actual imported
resource, and refuses missing/malformed archive or corrupt direct originals.
Android/web remain off by default pending independently verified export and
hardware performance. This resource closure alone is not a full exported
gameplay or rendered release qualification.
