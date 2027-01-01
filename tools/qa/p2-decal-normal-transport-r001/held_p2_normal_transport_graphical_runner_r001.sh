#!/usr/bin/env bash
# HELD public-only P2 synthetic NormalGL transport graphics successor. Prior original-input and graphics HOLDs preserved.
set -euo pipefail
umask 077
unset PYTHONOPTIMIZE
[[ "${P2_HOSTED_NORMAL_TRANSPORT_GRAPHICAL_GRANTED:-}" == 1 && "${GITHUB_ACTIONS:-}" == true && -d "${RUNNER_TEMP:-}" && "$#" == 3 ]]
GODOT="$(realpath -e "$1")"
FIXTURE="$(realpath -e "$2")"
COMPARE="$(realpath -e "$3")"
[[ -x "$GODOT" && -f "$FIXTURE" && -f "$COMPARE" ]]
[[ "$(sha256sum "$GODOT" | cut -d' ' -f1)" == f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3 ]]
[[ "$(sha256sum "$FIXTURE" | cut -d' ' -f1)" == fbe51b70df02bebabbc4a0813174a8fb5b05c8a338dacd69816dea983b2e7fc8 ]]
[[ "$(sha256sum "$COMPARE" | cut -d' ' -f1)" == d7348681eaa936b9988f58f9c2b152460679940c45aaaac750acf4e3f1661f9e ]]
[[ "$(wc -c < "$FIXTURE")" == 14806 && "$(wc -c < "$COMPARE")" == 10082 ]]
for cmd in curl python3 xvfb-run vulkaninfo timeout; do command -v "$cmd" >/dev/null; done
python3 -c 'import sys,PIL,numpy; from PIL import features; assert sys.flags.optimize==0; assert PIL.__version__=="13.0.0" and features.version_codec("zlib")=="1.3" and features.version_feature("zlib_ng")=="2.3.3" and numpy.__version__=="2.3.5"'
WORK="$(mktemp -d "${RUNNER_TEMP%/}/p2-synthetic.XXXXXX")"
PROJECT="$WORK/project"
RESULT="$WORK/result"
mkdir -p "$PROJECT/test_data/p2" "$RESULT" "$WORK/profile/"{home,data,cache,config}
export HOME="$WORK/profile/home" XDG_DATA_HOME="$WORK/profile/data" XDG_CACHE_HOME="$WORK/profile/cache" XDG_CONFIG_HOME="$WORK/profile/config"
cp "$FIXTURE" "$PROJECT/p2_native_decal_synthetic_graphical_held_r004.gd"
cp "$COMPARE" "$WORK/compare_p2_native_decal_synthetic_held_r004.py"
cat > "$PROJECT/project.godot" <<'PROJECT_GODOT'
config_version=5
[application]
config/name="P2 synthetic native Decal channel control"
[rendering]
renderer/rendering_method="forward_plus"
PROJECT_GODOT
# One exact creator static archive. No redirects/retry/additional asset.
curl --proto '=https' --tlsv1.2 --fail --silent --show-error --connect-timeout 15 --max-time 60 --max-filesize 2847635 -o "$WORK/source-1k.zip" 'https://cdn.livepbr.com/recipes/spalled-concrete-rusted-rebar-decal/spalled-concrete-rusted-rebar-decal_1k_pbr.zip'
timeout --kill-after=5s 90s python3 - "$WORK/source-1k.zip" "$PROJECT/test_data/p2" "$WORK/pack-receipt.json" <<'PACK'
import hashlib, io, pathlib, sys, zipfile, json, struct, zlib
from PIL import Image, features, _imaging
import PIL, numpy
assert sys.flags.optimize==0
H=lambda d:hashlib.sha256(d).hexdigest()
p=pathlib.Path(sys.argv[1]); out=pathlib.Path(sys.argv[2]); receipt=pathlib.Path(sys.argv[3])
assert not any(out.iterdir()) and not receipt.exists() and PIL.__version__=='13.0.0' and numpy.__version__=='2.3.5'
assert features.version_codec('zlib')=='1.3' and features.version_feature('zlib_ng')=='2.3.3'
assert _imaging.zlib_version=='1.3' and _imaging.zlib_ng_version=='2.3.3'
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
   if n=='BaseColor.png': assert im.info.get('srgb')==0 and im.info.get('gamma')==0.45455
   else: assert im.info.get('gamma')==1.0 and 'srgb' not in im.info
   assert 'icc_profile' not in im.info and 'transparency' not in im.info
   imgs[n]=im.copy()
def encode(im):
 b=io.BytesIO(); im.save(b,format='PNG',compress_level=9,optimize=False); return b.getvalue()
rgb=imgs['BaseColor.png']; alpha=imgs['Opacity.png']; ao=imgs['AO.png']; rough=imgs['Roughness.png']; metal=imgs['Metallic.png']
rgba=Image.merge('RGBA',(*rgb.split(),alpha))
orm=Image.merge('RGB',(ao,rough,metal))
assert tuple(i.tobytes() for i in rgba.split())==tuple(i.tobytes() for i in (*rgb.split(),alpha))
assert tuple(i.tobytes() for i in orm.split())==tuple(i.tobytes() for i in (ao,rough,metal))
# Only derived PNG compressed serialization may differ; decoded bytes and metadata are strict.
def png_chunks(data,mode,derived):
 assert data[:8]==b'\x89PNG\r\n\x1a\n' and 0<len(data)<=5*1024*1024
 pos=8; chunks=[]
 while pos<len(data):
  assert pos+12<=len(data)
  size=struct.unpack('>I',data[pos:pos+4])[0]; typ=data[pos+4:pos+8]
  assert size<=4*1024*1024 and pos+12+size<=len(data)
  payload=data[pos+8:pos+8+size]
  assert zlib.crc32(typ+payload)&0xffffffff==struct.unpack('>I',data[pos+8+size:pos+12+size])[0]
  tag=typ.decode('ascii'); chunks.append(tag)
  assert len(chunks)<=256
  if tag=='IHDR':
   assert len(chunks)==1 and len(payload)==13 and struct.unpack('>IIBBBBB',payload)==(1024,1024,8,6 if mode=='RGBA' else 2,0,0,0)
  if tag=='IEND': assert size==0 and pos+12==len(data)
  pos+=size+12
 assert pos==len(data) and chunks[0]=='IHDR' and chunks.count('IHDR')==1 and chunks[-1]=='IEND' and chunks.count('IEND')==1
 assert 'IDAT' in chunks
 ids=[i for i,tag in enumerate(chunks) if tag=='IDAT']
 assert ids==list(range(ids[0],ids[-1]+1))
 if derived: assert all(tag=='IDAT' for tag in chunks[1:-1])
 return chunks
NORMAL_ORIGINAL_BYTES = 704998
NORMAL_ORIGINAL_SHA = '32628c023e595b442296207a5cf06763d680c617523df612218df2331d54dee6'
NORMAL_TRANSPORT_BYTES = 704982
NORMAL_TRANSPORT_SHA = '2b3e3138fd879411ce86e6368417f68fc541971b194e9cfd594c701ba69f18c4'
NORMAL_AUTHORED_RGB_SHA = 'f4d65f07f0868413705faea04f7219294aa18cfde6234e0716b4152ba821255e'
NORMAL_ORIGINAL_IDAT_SHA = '83e924d84c79b7f2af1cb94f7527e34ae2c4f6e93a04b39a3fff0539c4505254'

def normal_transport(original):
    def H(data):
        return hashlib.sha256(data).hexdigest()
    def parse(data):
        assert data[:8] == b'\x89PNG\r\n\x1a\n'
        pos = 8
        chunks = []
        while pos < len(data):
            assert pos+12 <= len(data)
            size = struct.unpack('>I', data[pos:pos+4])[0]
            assert size <= 4*1024*1024 and pos+12+size <= len(data)
            tag = data[pos+4:pos+8]
            body = data[pos+8:pos+8+size]
            encoded = data[pos:pos+12+size]
            supplied = struct.unpack('>I', encoded[-4:])[0]
            assert zlib.crc32(tag+body)&0xffffffff == supplied
            chunks.append((tag, body, encoded))
            pos += 12+size
            assert len(chunks) <= 256
        assert pos == len(data) and chunks[0][0] == b'IHDR' and chunks[-1][:2] == (b'IEND',b'')
        return chunks
    assert len(original) == NORMAL_ORIGINAL_BYTES and H(original) == NORMAL_ORIGINAL_SHA
    source = parse(original)
    assert source[0][1] == struct.pack('>IIBBBBB',1024,1024,8,2,0,0,0)
    assert source[1][:2] == (b'gAMA', struct.pack('>I',100000))
    assert source[2][0] == b'pHYs'
    assert all(row[0] == b'IDAT' for row in source[3:-1])
    assert sum(row[0] == b'gAMA' for row in source) == 1 and len(source[1][2]) == 16
    assert H(b''.join(row[1] for row in source if row[0] == b'IDAT')) == NORMAL_ORIGINAL_IDAT_SHA
    # All ancillary/critical chunks except exact gAMA remain byte-identical and in order.
    transport = original[:8] + b''.join(row[2] for row in source if row[0] != b'gAMA')
    target = parse(transport)
    assert target == [row for row in source if row[0] != b'gAMA']
    assert len(transport) == NORMAL_TRANSPORT_BYTES and H(transport) == NORMAL_TRANSPORT_SHA
    assert H(b''.join(row[1] for row in target if row[0] == b'IDAT')) == NORMAL_ORIGINAL_IDAT_SHA
    with Image.open(io.BytesIO(original)) as before, Image.open(io.BytesIO(transport)) as after:
        assert before.format == after.format == 'PNG'
        assert before.mode == after.mode == 'RGB' and before.size == after.size == (1024,1024)
        assert before.info.get('gamma') == 1.0 and 'srgb' not in before.info
        assert dict(after.info) == {k:v for k,v in before.info.items() if k != 'gamma'}
        source_rgb = before.tobytes()
        target_rgb = after.tobytes()
        assert len(source_rgb) == 3145728 and source_rgb == target_rgb
        assert H(source_rgb) == H(target_rgb) == NORMAL_AUTHORED_RGB_SHA
    assert H(original) == NORMAL_ORIGINAL_SHA
    return transport

# Exact creator original retained in archive/blobs; only runtime transport derivative strips gAMA.
normal_runtime=normal_transport(blobs['NormalGL.png'])
outputs={
 'albedo':('BaseColor_RGBA.png',encode(rgba),'RGBA','c0d0db5e6d255f6ec34bbfdf3e56a9975255af1b06f0803f0c86e5cbfbf880fb',None),
 'orm':('ORM_RGB.png',encode(orm),'RGB','6564f57fbbfff822ffd0ca73acb9eae5537f76c66e7d691895869732ea545722',None),
 'normal':('NormalGL_transport.png',normal_runtime,'RGB','f4d65f07f0868413705faea04f7219294aa18cfde6234e0716b4152ba821255e','2b3e3138fd879411ce86e6368417f68fc541971b194e9cfd594c701ba69f18c4'),
}
maps={}
for role,(name,data,mode,pix,fixed_encoded_sha) in outputs.items():
 assert fixed_encoded_sha is None or (len(data)==704982 and H(data)==fixed_encoded_sha)
 chunks=png_chunks(data,mode,fixed_encoded_sha is None)
 with Image.open(io.BytesIO(data)) as im:
  assert im.format=='PNG' and im.mode==mode and im.size==(1024,1024) and H(im.tobytes())==pix
  if fixed_encoded_sha is None:
   assert not im.info
   source=rgba if role=='albedo' else orm
   assert im.tobytes()==source.tobytes()
  else:
   assert 'gamma' not in im.info and 'srgb' not in im.info and chunks[1]=='pHYs' and all(tag=='IDAT' for tag in chunks[2:-1])
   assert im.tobytes()==imgs['NormalGL.png'].tobytes()
 maps[role]={'file':name,'bytes':len(data),'encoded_sha256':H(data),'decoded_sha256':pix,'dimensions':[1024,1024],'mode':mode,'png_chunks':chunks}
for role,(name,data,mode,pix,fixed_encoded_sha) in outputs.items():
 with (out/name).open('xb') as f: f.write(data)
 assert H((out/name).read_bytes())==maps[role]['encoded_sha256']
assert H(p.read_bytes())=='c625d264628124d84e650995a4e6565a354507d1f30b8b49088eb4eeca7b18c1'
row={'scope':'P2_CC0_LOSSLESS_PACKED_INPUTS_ONLY','archive_sha256':H(p.read_bytes()),'archive_bytes':p.stat().st_size,'archive_crc_pass':True,'source_member_sha256':{**{prefix+n:sha for n,(_,sha,_) in spec.items()},'LICENSE-CC0.txt':H(license_bytes)},'source_channel_samples':7340032,'source_channel_mismatches':0,'derived_png_contract':'8-bit RGB/RGBA; IHDR+IDAT+IEND only; CRC exact; no ancillary metadata; no color conversion/premultiply','maps':maps,'normal_transport':{'original_file':prefix+'NormalGL.png','original_bytes':NORMAL_ORIGINAL_BYTES,'original_encoded_sha256':NORMAL_ORIGINAL_SHA,'derivative_file':'NormalGL_transport.png','derivative_bytes':NORMAL_TRANSPORT_BYTES,'derivative_encoded_sha256':NORMAL_TRANSPORT_SHA,'removed_chunk':'gAMA','removed_bytes':16,'gamma_integer':100000,'original_idat_sha256':NORMAL_ORIGINAL_IDAT_SHA,'derivative_idat_sha256':NORMAL_ORIGINAL_IDAT_SHA,'authored_rgb_sha256':NORMAL_AUTHORED_RGB_SHA,'equal_samples':3145728,'source_bytes_preserved':True},'codec':{'pillow':PIL.__version__,'numpy':numpy.__version__,'optimize':sys.flags.optimize,'zlib':features.version_codec('zlib'),'zlib_ng':features.version_feature('zlib_ng')}}
with receipt.open('x',encoding='utf-8') as f: json.dump(row,f,sort_keys=True,indent=2)
print('P2_SEMANTIC_PACK_PASS source_members=8 license=CC0-1.0 channel_samples_equal=7340032 decoded_sha=3 derived_encoded_sha_observed=2 normal_original_encoded_exact=1 normal_transport_encoded_exact=1')
print('P2_NORMAL_TRANSPORT_PACK_PASS removed_gAMA_bytes=16 normal_authored_rgb_samples_equal=3145728 original_idat_unchanged=true derivative_encoded_sha='+NORMAL_TRANSPORT_SHA)
print('P2_SEMANTIC_PACK_ACTUAL_MAPS '+json.dumps(maps,sort_keys=True))
PACK
PACK_RECEIPT_SHA="$(sha256sum "$WORK/pack-receipt.json" | cut -d' ' -f1)"
(cd "$PROJECT"; find . -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) > "$WORK/source.sha256"
# One actual Vulkan graphical Forward+ job, never a headless render or GL fallback.
timeout --kill-after=5s 30s xvfb-run -a -s '-screen 0 960x720x24' vulkaninfo --summary > "$WORK/vulkan.log" 2>&1
grep -F 'GPU' "$WORK/vulkan.log" >/dev/null
timeout --kill-after=5s 45s "$GODOT" --headless --path "$PROJECT" --check-only --script res://p2_native_decal_synthetic_graphical_held_r004.gd > "$WORK/parser.log" 2>&1
if grep -E 'SCRIPT ERROR|ERROR:|Parse Error|WARNING:' "$WORK/parser.log"; then exit 2; fi
timeout --kill-after=10s 180s env P2_SYNTHETIC_GRAPHICAL_REVIEW=1 P2_SYNTHETIC_RENDERER=forward_plus P2_SYNTHETIC_OUT="$RESULT" P2_SYNTHETIC_PACK_RECEIPT="$WORK/pack-receipt.json" P2_SYNTHETIC_PACK_RECEIPT_SHA="$PACK_RECEIPT_SHA" xvfb-run -a -s '-screen 0 960x720x24' "$GODOT" --path "$PROJECT" --rendering-method forward_plus --rendering-driver vulkan --audio-driver Dummy --script res://p2_native_decal_synthetic_graphical_held_r004.gd > "$WORK/native.log" 2>&1
if grep -E 'SCRIPT ERROR|ERROR:|Parse Error|WARNING:|P2_SYNTHETIC_DECAL_HOLD' "$WORK/native.log"; then exit 2; fi
[[ "$(grep -Fxc 'P2_SYNTHETIC_NATIVE_DECAL_CAPTURE_READY forward_plus frames=10 compare_required=true' "$WORK/native.log")" == 1 ]]
[[ "$(find "$RESULT" -maxdepth 1 -type f -name '*.png' | wc -l)" == 10 ]]
[[ "$(find "$RESULT" -maxdepth 1 -type f | wc -l)" == 11 ]]
RECEIPT_SHA="$(sha256sum "$RESULT/receipt.json" | cut -d' ' -f1)"
timeout --kill-after=5s 30s python3 "$WORK/compare_p2_native_decal_synthetic_held_r004.py" "$RESULT" forward_plus "$RECEIPT_SHA" "$WORK/pack-receipt.json" "$PACK_RECEIPT_SHA" > "$WORK/comparator.log"
[[ "$(sha256sum "$WORK/pack-receipt.json" | cut -d' ' -f1)" == "$PACK_RECEIPT_SHA" ]]
grep -F '"status": "ACTUAL_SYNTHETIC_NATIVE_DECAL_CHANNEL_CONTROL_PASS_ONLY"' "$WORK/comparator.log" >/dev/null
(cd "$PROJECT"; sha256sum -c "$WORK/source.sha256"; find . -type f -not -path './.godot/*' -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) > "$WORK/postcheck.log"
# Recompute non-cache path+hash census independently, do not ignore extra source files.
(cd "$PROJECT"; find . -type f -not -path './.godot/*' -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) | cmp - "$WORK/source.sha256"
[[ "$(sha256sum "$FIXTURE" | cut -d' ' -f1)" == fbe51b70df02bebabbc4a0813174a8fb5b05c8a338dacd69816dea983b2e7fc8 ]]
[[ "$(sha256sum "$COMPARE" | cut -d' ' -f1)" == d7348681eaa936b9988f58f9c2b152460679940c45aaaac750acf4e3f1661f9e ]]
# Only source-safe scoped numeric report; no artifact upload, no raw/image publication.
cat "$WORK/comparator.log"
echo "P2_HOSTED_NORMAL_TRANSPORT_SYNTHETIC_RESULT parser=0 native=0 comparator=0 source_exact=true renderer=forward_plus receipt_sha=$RECEIPT_SHA pack_receipt_sha=$PACK_RECEIPT_SHA prior_encoded_and_original_normal_holds_preserved=true"
