"""Validate real frames, merge source and actual native pose/renderer receipts; silent video."""
from pathlib import Path
import hashlib,json,subprocess,sys,shutil
from PIL import Image
import numpy as np
out=Path(sys.argv[1]);stage=Path(sys.argv[2]);source=Path(__file__).with_name('source_manifest.json')
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
r=json.loads((out/'render-receipt.json').read_text())
assert r['status']=='NATIVE_MOBILE_SOURCE_VIEW_PASS' and r['renderer']=='mobile' and r['adapter']
pose_lines=[i for i in (out/'pose.log').read_text().splitlines() if i.startswith('NATIVE_EXACT_POSE_PASS ')]
assert len(pose_lines)==1
pose=json.loads(pose_lines[0].split(' ',1)[1]);assert pose['actual_mesh_frame_samples_including_loop_boundary']==116 and pose['unique_source_frames']==54 and pose['max_source_position_error_m']<.00005
decode=json.loads((stage/'decode-proof.json').read_text());export=json.loads((out/'converter.log').read_text().strip().splitlines()[-1])
assert decode['source_pins']==json.loads(source.read_text())['files'] and export['output_sha256']==sha(stage/'Ortnok-Medium-Source-CombatSamples.glb')
assert export['unique_source_frames']==54 and export['morph_targets_per_mesh']==53 and export['triangles']==1222
assert [x['name'] for x in r['source_clips']]==['stand0','walk0','shoot_melee','death1','dead1']
assert [x['frames'] for x in r['source_clips']]==[24,32,5,31,1]
assert export['clips']==['stand0','walk0','shoot_melee','death1','dead1']
parts=[];frame_receipts=[]
for i,row in enumerate(r['source_clips']):
 folder=out/row['folder'];files=sorted(folder.glob('*.png'))
 assert len(files)==row['frames'] and [f.name for f in files]==[f'{k:04d}.png' for k in range(row['frames'])]
 hashes=[]
 for f in files:
  with Image.open(f) as im:
   assert im.size==(800,720)
   a=np.asarray(im.convert('RGB'))
   assert np.std(a)>4 and np.count_nonzero(np.max(abs(a.astype('i2')-a[0,0]),axis=-1)>12)>5000
  hashes.append(sha(f))
 assert len(set(hashes))>=max(1,row['frames']//2),row['name']
 frame_receipts.append({'clip':row['name'],'frames':len(files),'unique_frame_hashes':len(set(hashes)),'frame_sha256':hashes})
 dest=out/f'{i:02}-preview.mp4'
 labels={'stand0':'Original stand','walk0':'Original walk','shoot_melee':'Original body action (no prop / hit claim)','death1':'Original collapse','dead1':'Original terminal pose (1s editorial hold)'}
 label=labels[row['name']]
 vf=f"fps=24,drawtext=text='{label}':fontcolor=white:fontsize=22:box=1:boxcolor=black@0.6:x=(w-tw)/2:y=20,format=yuv420p"
 if row['name']=='dead1':
  cmd=['ffmpeg','-hide_banner','-loglevel','error','-loop','1','-framerate','24','-i',str(files[0]),'-frames:v','24','-vf',vf,'-c:v','libx264','-crf','18','-an',str(dest)]
 else:
  cmd=['ffmpeg','-hide_banner','-loglevel','error','-framerate',str(row['sample_fps']),'-i',str(folder/'%04d.png'),'-frames:v',str(round(row['captured_seconds']*24)),'-vf',vf,'-c:v','libx264','-crf','18','-an',str(dest)]
 subprocess.run(cmd,check=True);parts.append(dest)
(out/'concat.txt').write_text(''.join(f"file '{p.resolve()}'\n" for p in parts))
video=out/'Ortnok-Original-Source-Actions.mp4'
subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-f','concat','-safe','0','-i',str(out/'concat.txt'),'-c','copy','-movflags','+faststart',str(video)],check=True)
front=out/'front.png';shutil.copyfile(out/'stand0'/'0000.png',front)
checks=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',str(video)]))
assert len(checks['streams'])==1 and checks['streams'][0]['codec_type']=='video'
receipt={'status':'PASS_SOURCE_ONLY_NATIVE_MOBILE_PREVIEW','source':json.loads(source.read_text()),'source_decode':decode,'source_export':export,'hosted_exact_array_manifest_sha256':sha(Path(__file__).with_name('exact-array-manifest.json')),'native_pose':pose,'native_render':r,'frames':frame_receipts,'video_sha256':sha(video),'front_sha256':sha(front),'video_stream':checks['streams'][0],'timing_policy':'nominal authored ANM fps; integer-ms source scheduler truncates 1000/fps and has queue/reset semantics not reconstructed. Nonloop original terminal key displayed one nominal frame interval. dead1 is one actual rendered terminal key held 1s editorially, not added source animation. No cross-action transitions or impact claim.','source_material':'original RGB diffuse only, source normal shader omitted','license_scope':'GPL2 source obligations; rendered diagnostic only, not asset distribution','native_phone_or_gameplay_test':False}
(out/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
