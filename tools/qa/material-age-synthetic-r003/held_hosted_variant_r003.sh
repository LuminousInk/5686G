#!/usr/bin/env bash
# HELD ONLY. Run a single native graphical synthetic variant after #209 canonical
# and explicit root admission. Never current game, device or private art.
set -euo pipefail
test "${LONESTAR_R003_HOSTED_ROOT_GRANTED:-}" = "1"
test "$#" -eq 5
stage="$(realpath "$1")"; receipt_sha="$2"; godot="$(realpath "$3")"; variant="$4"; run="$5"
test -d "$stage" && test ! -e "$run" && test ! -L "$run" && test -x "$godot"
test "$receipt_sha" = "$(sha256sum "$stage/stage-receipt.json" | cut -d' ' -f1)"
test "$(sha256sum "$godot" | cut -d' ' -f1)" = f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3
case "$variant" in
 forward) renderer=forward_plus; driver=vulkan ;;
 compat_atlas_plain|compat_probe_plain|compat_atlas_plate|compat_probe_plate|compat_atlas_soil|compat_probe_soil|mobile_atlas_plain|mobile_probe_plain|mobile_atlas_plate|mobile_probe_plate|mobile_atlas_soil|mobile_probe_soil) renderer=gl_compatibility; driver=opengl3 ;;
 *) echo HOLD_UNKNOWN_VARIANT; exit 91;;
esac
verify_stage() {
 PYTHONDONTWRITEBYTECODE=1 python3 -B - "$stage" "$receipt_sha" <<'PY'
import sys,pathlib,json,hashlib
p=pathlib.Path(sys.argv[1]);raw=(p/'stage-receipt.json').read_bytes();H=lambda b:hashlib.sha256(b).hexdigest();assert H(raw)==sys.argv[2];r=json.loads(raw)
assert r['scope']=='PUBLIC SYNTHETIC SHADER FIXTURE STAGED ONLY. No private assets or game/appearance claims. No engine executed.' and r['no_engine'] is True
assert r['candidate_manifest_sha256']=='d439f4e7edbdffd6b60ae0f5152be2648b25c061fd11cefdb966a3994152d3e1'
assert r['fixture_sha256']=='d45a2b8698d9cea4e01cee551cc0b4a324e59af36dec1cc0eac5fcc1c8fabc5c'
assert set(r['project_files'])=={'baseline','candidate'}
for role,rows in r['project_files'].items():
 root=p/role;assert len(rows)==(11 if role=='baseline' else 12)
 listed={x['path'] for x in rows};assert len(listed)==len(rows)
 for x in rows:
  q=root/x['path'];assert q.is_file() and not q.is_symlink() and q.resolve().is_relative_to(root) and q.stat().st_size==x['bytes'] and H(q.read_bytes())==x['sha256']
 # Engine-generated project cache is isolated and never uploaded.
 actual={str(q.relative_to(root)) for q in root.rglob('*') if q.is_file() and '.godot' not in q.relative_to(root).parts}
 # Godot may generate GDScript UID sidecar; it is engine-only, never source input.
 actual={s for s in actual if s!='synthetic_control.gd.uid'}
 assert actual==listed
assert r['comparison']['sha256']=='0a6bf61cd0777fe8f90c9576d95881e4b35e853d3520e2332f927cb01720457e'
q=p/r['comparison']['path'];assert q.is_file() and not q.is_symlink() and H(q.read_bytes())==r['comparison']['sha256']
print('EXACT_PUBLIC_STAGE_PINS_PASS')
PY
}
verify_stage
mkdir "$run"; run="$(realpath "$run")"; test ! "$run" = "$stage"
export LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=2 OMP_NUM_THREADS=2 OPENBLAS_NUM_THREADS=2
for role in baseline candidate; do
 p="$stage/$role"; d="$run/$role"; mkdir "$d" "$d/frames" "$d/home" "$d/data" "$d/config" "$d/cache"
 export HOME="$d/home" XDG_DATA_HOME="$d/data" XDG_CONFIG_HOME="$d/config" XDG_CACHE_HOME="$d/cache"
 unset LONESTAR_PRIVATE_NAMED_DAY2 LONESTAR_OWNER_AUTHENTIC_RAIL_REVIEW || true
 # Same explicit real backend each input. Check-only is parser evidence, NOT graphics.
 set +e
 timeout --kill-after=5s 45s "$godot" --headless --path "$p" --rendering-method "$renderer" --check-only --script res://synthetic_control.gd >"$d/parser.log" 2>&1
 code=$?; echo "$code" >"$d/parser.exit"
 set -e
 if test "$code" -ne 0 || grep -Eiq 'SCRIPT ERROR|Parse Error|ERROR:' "$d/parser.log"; then echo HOLD_PARSER; exit 92; fi
 extra=(); test "$role" != candidate || extra+=(--candidate)
 set +e
 timeout --kill-after=5s 120s xvfb-run -a "$godot" --path "$p" --rendering-method "$renderer" --rendering-driver "$driver" --audio-driver Dummy --script res://synthetic_control.gd -- --variant="$variant" --expected-renderer="$renderer" --output-dir="$d/frames" "${extra[@]}" >"$d/native.log" 2>&1
 code=$?; echo "$code" >"$d/native.exit"
 set -e
 if test "$code" -ne 0 || grep -Eiq 'SCRIPT ERROR|Parse Error|shader compilation failed|ERROR:|SYNTHETIC_SHADER_HOLD' "$d/native.log"; then echo HOLD_REAL_GRAPHICS; exit 93; fi
 test "$(grep -c '^R003_SYNTHETIC_SHADER_CAPTURE_ONLY_READY ' "$d/native.log")" -eq 1
 test -s "$d/frames/receipt.json"
 verify_stage
done
PYTHONDONTWRITEBYTECODE=1 python3 -B "$stage/compare_controls.py" "$run/baseline/frames" "$run/candidate/frames" >"$run/comparison.json"
verify_stage
sha256sum "$run/comparison.json" "$run/"*/native.log "$run/"*/parser.log
cat "$run/comparison.json"
