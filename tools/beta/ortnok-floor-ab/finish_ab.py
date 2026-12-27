"""Actual native Mobile paired frames and fixed-plane receipts, silent video only."""
from pathlib import Path
import hashlib,json,subprocess,sys,shutil
import numpy as np
from PIL import Image
out,stage=map(Path,sys.argv[1:3]);pack=Path(__file__).resolve().parent
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
source=json.loads((pack/'source_manifest.json').read_text())
decode=json.loads((stage/'decode-proof.json').read_text());assert decode['source_pins']==source['files']
h1='32b94adc06304084d05a54ebae9161e5f2ad323ca5faebf396db8d3889a05a5f';h2='c0f52965a2de5918aff2acccea8edabf3a099864c63a899f72d073d396e772bc'
assert sha(stage/'Ortnok-Medium-Source-CombatSamples.glb')==h1 and sha(stage/'Ortnok-Medium-Source-CombatSamples-Death2.glb')==h2
common=json.loads((out/'common-source-proof.json').read_text());assert common['status']=='EXACT_COMMON_SOURCE_PARITY_AND_DEATH2_SERIALIZED_SOURCE_PASS' and common['common_source_frames']==23 and common['common_geometry_morph_normal_and_timing_arrays_exact']
native=[]
for num in (1,2):
 lines=[l for l in (out/f'death{num}-floor.log').read_text().splitlines() if l.startswith('ORTNOK_FLOOR_NATIVE_PASS ')]
 assert len(lines)==1
 r=json.loads(lines[0].split(' ',1)[1]);assert r['samples']==64 and r['source_death_key_count']==31 and r['source_death_midpoint_count']==30 and r['terminal_samples']==3
 assert r['all106_source_tracks_exact'] and r['private_library_isolated'] and r['source_animation_duration_unchanged'] and r['adapted_native_min_y']>=-3e-6 and r['max_source_local_vertex_difference_m']<2e-6
 native.append(r)
render=json.loads((out/'receipt.json').read_text());assert render['status']=='ACTUAL_NATIVE_GRAPHICAL_AB_CAPTURE' and render['renderer']=='mobile' and render['adapter'] and render['frames']==39 and render['resolution']==[1100,720]
assert render['original_clip_hashes']==[h1,h2] and render['offset_proof_hashes']==[sha(pack/'floor-offset-proof-death1.json'),sha(pack/'floor-offset-proof-death2.json')]
assert render['same_comparison_camera'] and render['same_diagnostic_plane'] and render['no_physical_collision']
files=sorted(out.glob('*.png'));assert [f.name for f in files]==[f'{k:04d}.png' for k in range(39)]
hashes=[]
for f in files:
 with Image.open(f) as im:
  assert im.size==(1100,720)
  a=np.asarray(im.convert('RGB'))
  assert np.std(a)>4
  assert np.std(a[:,0:550])>4 and np.std(a[:,550:])>4
 hashes.append(sha(f))
assert len(set(hashes[:31]))>=22
assert [x['source_key'] for x in render['captures']]==list(range(31))+[30]*8
p1=json.loads((pack/'floor-offset-proof-death1.json').read_text());p2=json.loads((pack/'floor-offset-proof-death2.json').read_text())
for row in render['captures']:
 k=row['source_key'];assert abs(row['death1_y']-p1['source_keys'][k]['offset_y_m'])<3e-6 and abs(row['death2_y']-p2['source_keys'][k]['offset_y_m'])<3e-6
video=out/'Ortnok-Floor-Adaptation-AB.mp4'
subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-framerate','18','-i',str(out/'%04d.png'),'-c:v','libx264','-crf','18','-pix_fmt','yuv420p','-an','-movflags','+faststart',str(video)],check=True)
streams=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',str(video)]))['streams']
assert len(streams)==1 and streams[0]['codec_type']=='video'
contact=out/'contact.png';terminal=out/'terminal.png'
shutil.copyfile(out/'0015.png',contact);shutil.copyfile(out/'0030.png',terminal)
receipt={'status':'PASS_ACTUAL_NATIVE_MOBILE_FIXED_PLANE_AB_ART_HOLD','source':source,'source_decode':decode,'source_glb_hashes':[h1,h2],'source_common_exact_parity':common,'native_floor_proofs':native,'native_render':render,'actual_frame_sha256':hashes,'actual_unique_key_frame_count':len(set(hashes[:31])),'contact_png_sha256':sha(contact),'terminal_png_sha256':sha(terminal),'silent_video_sha256':sha(video),'video_stream':streams[0],'scope':'Exact original authored death1 vs death2 body poses, minimal derived visual root-Y only. Nominal 18fps source keys, 8 terminal display frames. Fixed rendered plane only; no physical collision, game integration, device performance, graphic contact or art approval. GPL2 source obligations remain before distribution.'}
(out/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
