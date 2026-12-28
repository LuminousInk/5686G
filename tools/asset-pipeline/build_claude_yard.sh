#!/usr/bin/env bash
# Reproduce Claude's original authored yard archive outside tracked Git data.
set -euo pipefail
cd "$(dirname "$0")/../.."
BLENDER="${BLENDER:-blender}"
KITS="${YARD_KITS_DIR:-$PWD/.cache/claude-yard-kits}"
JOBS=(boxcar_oxide boxcar_teal boxcar_ochre boxcar_gate tankcar_bone tankcar_soot container_oxide container_teal container_ochre container_bone)
for job in "${JOBS[@]}"; do
    "$BLENDER" -b --python-exit-code 1 -P tools/asset-pipeline/build_yard_props.py -- --only "$job"
done
python tools/asset-pipeline/fetch_temple.py "$KITS"
python tools/asset-pipeline/bake_temple.py "$KITS" src/archive/temple
"$BLENDER" -b --python-exit-code 1 -P tools/asset-pipeline/reduce_props.py -- "$KITS" src/archive/temple
python tools/asset-pipeline/fetch_temple.py "$KITS" yard
mkdir -p src/archive/yard
"$BLENDER" -b --python-exit-code 1 -P tools/asset-pipeline/reduce_props.py -- "$KITS" src/archive/yard yard
python - <<'PY'
from pathlib import Path
import json
root=Path('src/archive')
names=[f'freight/{n}.gltf' for n in ('boxcar_oxide','boxcar_teal','boxcar_ochre','boxcar_gate','tankcar_bone','tankcar_soot','container_oxide','container_teal','container_ochre','container_bone')]+['temple/temple.gltf']
for name in names:
    p=root/name
    j=json.loads(p.read_text())
    for item in j.get('buffers',[])+j.get('images',[]):
        uri=item.get('uri','')
        if uri and not uri.startswith('data:'):
            f=(p.parent/uri).resolve()
            assert root.resolve() in f.parents and f.is_file() and f.stat().st_size>0,(name,uri)
print('Claude yard archive dependency closure PASS:',len(names),'exact authored scenes')
PY
echo 'Archive generated locally. These files remain gitignored; actual Godot import and native tests are separate.'
