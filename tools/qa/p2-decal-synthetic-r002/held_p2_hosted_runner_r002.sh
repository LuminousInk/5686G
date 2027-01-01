#!/usr/bin/env bash
# HELD public-only synthetic P2 native Decal. Run only after explicit separate approval.
set -euo pipefail
umask 077
unset PYTHONOPTIMIZE
[[ "${P2_HOSTED_GRANTED:-}" == 1 && "${GITHUB_ACTIONS:-}" == true && -d "${RUNNER_TEMP:-}" && "$#" == 3 ]]
GODOT="$(realpath -e "$1")"
FIXTURE="$(realpath -e "$2")"
COMPARE="$(realpath -e "$3")"
[[ -x "$GODOT" && -f "$FIXTURE" && -f "$COMPARE" ]]
[[ "$(sha256sum "$GODOT" | cut -d' ' -f1)" == f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3 ]]
[[ "$(sha256sum "$FIXTURE" | cut -d' ' -f1)" == 8a2f28b6a5afa81dcff57cac6eced60059860d9dd6892773bb68f254c851ab6d ]]
[[ "$(sha256sum "$COMPARE" | cut -d' ' -f1)" == 23543a1a523d4c3e063ca9339e77e1304f9653e81d44ec6774621e5d4eb11d25 ]]
[[ "$(wc -c < "$FIXTURE")" == 9770 && "$(wc -c < "$COMPARE")" == 5443 ]]
for cmd in curl python3 xvfb-run vulkaninfo timeout; do command -v "$cmd" >/dev/null; done
python3 -c 'import sys,PIL,numpy; from PIL import features; assert sys.flags.optimize==0; assert PIL.__version__=="13.0.0" and features.version_codec("zlib")=="1.3.1" and numpy.__version__=="2.3.5"'
WORK="$(mktemp -d "${RUNNER_TEMP%/}/p2-synthetic.XXXXXX")"
PROJECT="$WORK/project"
RESULT="$WORK/result"
mkdir -p "$PROJECT/test_data/p2" "$RESULT" "$WORK/profile/"{home,data,cache,config}
export HOME="$WORK/profile/home" XDG_DATA_HOME="$WORK/profile/data" XDG_CACHE_HOME="$WORK/profile/cache" XDG_CONFIG_HOME="$WORK/profile/config"
cp "$FIXTURE" "$PROJECT/p2_native_decal_synthetic_graphical_held_r001.gd"
cp "$COMPARE" "$WORK/compare_p2_native_decal_synthetic_held_r002.py"
cat > "$PROJECT/project.godot" <<'PROJECT_GODOT'
config_version=5
[application]
config/name="P2 synthetic native Decal channel control"
[rendering]
renderer/rendering_method="forward_plus"
PROJECT_GODOT
# One exact creator static archive. No redirects/retry/additional asset.
curl --proto '=https' --tlsv1.2 --fail --silent --show-error --connect-timeout 15 --max-time 60 --max-filesize 2847635 -o "$WORK/source-1k.zip" 'https://cdn.livepbr.com/recipes/spalled-concrete-rusted-rebar-decal/spalled-concrete-rusted-rebar-decal_1k_pbr.zip'
timeout --kill-after=5s 90s python3 - "$WORK/source-1k.zip" "$PROJECT/test_data/p2" <<'PACK'
import hashlib, io, pathlib, sys, zipfile
from PIL import Image, features
import PIL
assert sys.flags.optimize==0
H=lambda d:hashlib.sha256(d).hexdigest()
p=pathlib.Path(sys.argv[1]); out=pathlib.Path(sys.argv[2])
assert not any(out.iterdir()) and PIL.__version__=='13.0.0' and features.version_codec('zlib')=='1.3.1'
assert p.stat().st_size==2847635 and H(p.read_bytes())=='c625d264628124d84e650995a4e6565a354507d1f30b8b49088eb4eeca7b18c1'
prefix='spalled-concrete-rusted-rebar-decal_'
spec={
 'BaseColor.png':(707583,'cd5ceeacb1b22b9ec5ce02c273594e28a06e44ddfc045f9ad49c14810a6b19db','RGB'),
 'NormalGL.png':(704998,'32628c023e595b442296207a5cf06763d680c617523df612218df2331d54dee6','RGB'),
 'Roughness.png':(305710,'eca1274d3bcdb3c95d5a84f0fc291460cd79777703954e7b00ab3c5eb0449d75','L'),
 'Metallic.png':(20677,'180c42a4b9eac6f611b548174982d810edebd66fecf37667b59a7202691ee451','L'),
 'AO.png':(96571,'0f1385b2008d28380e492fb44c99b4e7b38680435b86a45c2d73d9bd8cb04987','L'),
 'Height.png':(947224,'c68d5b120e444020970918b0a427ccbae28545ce29e8e5c8a29665e6493a2455','I;16'),
 'Opacity.png':(62822,'ebf7c6cb75d54d41a8d09a1dfb1a44d50811e99b5ee6a9ba4609d5efa2d110a4','L'),
}
with zipfile.ZipFile(p) as z:
 members=z.infolist(); names=[m.filename for m in members]
 assert len(names)==8 and len(set(n.casefold() for n in names))==8
 assert set(names)=={prefix+n for n in spec}|{'LICENSE-CC0.txt'}
 assert all(m.create_system==0 and m.external_attr==0 and m.flag_bits==0x800 and m.compress_type==zipfile.ZIP_STORED and not m.is_dir() for m in members)
 assert sum(m.file_size for m in members)<4*1024*1024 and z.testzip() is None
 license_bytes=z.read('LICENSE-CC0.txt')
 assert len(license_bytes)==732 and H(license_bytes)=='72ebe5704b5c0a9b41b62277a28abad6b27b98b1bda1d586b704d9a606ee4fb6'
 blobs={}; imgs={}
 for n,(size,sha,mode) in spec.items():
  b=z.read(prefix+n)
  assert len(b)==size and H(b)==sha
  blobs[n]=b
  with Image.open(io.BytesIO(b)) as im:
   assert im.format=='PNG' and im.size==(1024,1024) and im.mode==mode
   imgs[n]=im.copy()
def encode(im):
 b=io.BytesIO(); im.save(b,format='PNG',compress_level=9,optimize=False); return b.getvalue()
rgb=imgs['BaseColor.png']; alpha=imgs['Opacity.png']; ao=imgs['AO.png']; rough=imgs['Roughness.png']; metal=imgs['Metallic.png']
rgba=Image.merge('RGBA',(*rgb.split(),alpha))
orm=Image.merge('RGB',(ao,rough,metal))
assert tuple(i.tobytes() for i in rgba.split())==tuple(i.tobytes() for i in (*rgb.split(),alpha))
assert tuple(i.tobytes() for i in orm.split())==tuple(i.tobytes() for i in (ao,rough,metal))
outputs={
 'BaseColor_RGBA.png':(encode(rgba),869352,'599cba0d4de573a0364ea6f5c61f49980d67e0994ef951c59a6d94f092a440ea','RGBA','c0d0db5e6d255f6ec34bbfdf3e56a9975255af1b06f0803f0c86e5cbfbf880fb'),
 'ORM_RGB.png':(encode(orm),515763,'092c5cdeafeda1d9bcf363706223ca58d7a600f6688a99d0647254249091d7d4','RGB','6564f57fbbfff822ffd0ca73acb9eae5537f76c66e7d691895869732ea545722'),
 prefix+'NormalGL.png':(blobs['NormalGL.png'],704998,'32628c023e595b442296207a5cf06763d680c617523df612218df2331d54dee6','RGB','f4d65f07f0868413705faea04f7219294aa18cfde6234e0716b4152ba821255e'),
}
for name,(data,size,sha,mode,pix) in outputs.items():
 assert len(data)==size and H(data)==sha
 with Image.open(io.BytesIO(data)) as im:
  assert im.format=='PNG' and im.mode==mode and im.size==(1024,1024) and H(im.tobytes())==pix
for name,(data,size,sha,mode,pix) in outputs.items():
 with (out/name).open('xb') as f: f.write(data)
 assert H((out/name).read_bytes())==sha
assert H(p.read_bytes())=='c625d264628124d84e650995a4e6565a354507d1f30b8b49088eb4eeca7b18c1'
print('P2_EXACT_PACK_PASS source_members=8 license=CC0-1.0 channel_samples_equal=7340032 output_file_and_pixel_sha=3')
PACK
(cd "$PROJECT"; find . -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) > "$WORK/source.sha256"
# One actual Vulkan graphical Forward+ job, never a headless render or GL fallback.
timeout --kill-after=5s 30s xvfb-run -a -s '-screen 0 960x720x24' vulkaninfo --summary > "$WORK/vulkan.log" 2>&1
grep -F 'GPU' "$WORK/vulkan.log" >/dev/null
timeout --kill-after=5s 45s "$GODOT" --headless --path "$PROJECT" --check-only --script res://p2_native_decal_synthetic_graphical_held_r001.gd > "$WORK/parser.log" 2>&1
if grep -E 'SCRIPT ERROR|ERROR:|Parse Error|WARNING:' "$WORK/parser.log"; then exit 2; fi
timeout --kill-after=10s 180s env P2_SYNTHETIC_GRAPHICAL_REVIEW=1 P2_SYNTHETIC_RENDERER=forward_plus P2_SYNTHETIC_OUT="$RESULT" xvfb-run -a -s '-screen 0 960x720x24' "$GODOT" --path "$PROJECT" --rendering-method forward_plus --rendering-driver vulkan --audio-driver Dummy --script res://p2_native_decal_synthetic_graphical_held_r001.gd > "$WORK/native.log" 2>&1
if grep -E 'SCRIPT ERROR|ERROR:|Parse Error|WARNING:|P2_SYNTHETIC_DECAL_HOLD' "$WORK/native.log"; then exit 2; fi
[[ "$(grep -Fxc 'P2_SYNTHETIC_NATIVE_DECAL_CAPTURE_READY forward_plus frames=10 compare_required=true' "$WORK/native.log")" == 1 ]]
[[ "$(find "$RESULT" -maxdepth 1 -type f -name '*.png' | wc -l)" == 10 ]]
[[ "$(find "$RESULT" -maxdepth 1 -type f | wc -l)" == 11 ]]
RECEIPT_SHA="$(sha256sum "$RESULT/receipt.json" | cut -d' ' -f1)"
timeout --kill-after=5s 30s python3 "$WORK/compare_p2_native_decal_synthetic_held_r002.py" "$RESULT" forward_plus "$RECEIPT_SHA" > "$WORK/comparator.log"
grep -F '"status": "ACTUAL_SYNTHETIC_NATIVE_DECAL_CHANNEL_CONTROL_PASS_ONLY"' "$WORK/comparator.log" >/dev/null
(cd "$PROJECT"; sha256sum -c "$WORK/source.sha256"; find . -type f -not -path './.godot/*' -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) > "$WORK/postcheck.log"
# Recompute non-cache path+hash census independently, do not ignore extra source files.
(cd "$PROJECT"; find . -type f -not -path './.godot/*' -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) | cmp - "$WORK/source.sha256"
[[ "$(sha256sum "$FIXTURE" | cut -d' ' -f1)" == 8a2f28b6a5afa81dcff57cac6eced60059860d9dd6892773bb68f254c851ab6d ]]
[[ "$(sha256sum "$COMPARE" | cut -d' ' -f1)" == 23543a1a523d4c3e063ca9339e77e1304f9653e81d44ec6774621e5d4eb11d25 ]]
# Only source-safe scoped numeric report; no artifact upload, no raw/image publication.
cat "$WORK/comparator.log"
echo "P2_HOSTED_SYNTHETIC_RESULT parser=0 native=0 comparator=0 source_exact=true renderer=forward_plus receipt_sha=$RECEIPT_SHA"
