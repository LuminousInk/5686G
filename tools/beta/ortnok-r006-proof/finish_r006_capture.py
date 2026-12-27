"""Verify actual native source/game events and encode only actual rendered images."""
from pathlib import Path
import json,hashlib,sys,subprocess,shutil
from PIL import Image
frames,out=map(Path,sys.argv[1:3])
receipt=json.loads((frames/'ranged-encounter-receipt.json').read_text())
assert receipt['status']=='PASS' and receipt['renderer']=='mobile' and receipt['frames']==72 and receipt['actual_rendered_frames']==72 and receipt['touch_hud_enabled'] is True
assert receipt['source_glb_sha256']=='0cb89221c181861a4347644ca63eb3976e03a29d9265f9dfe2821cf4ac36c361'
assert receipt['source_tag_sha256']=='ab5738880d2bfacc902e7e3e9534e6a53afaddd7c9738b8287795ef79074d541'
assert receipt['source_tag_origin_error_m']<1e-5 and receipt['source_tag_live_action_samples']>=4 and len(receipt['events'])>=2
assert receipt['player_end_hp']<receipt['player_start_hp'] and not receipt['failures']
events=receipt['events']
assert all(e['clip']=='shoot_rifle' and e['state']=='attack' and e['before']-e['after']==12 and e['cooldown']==64 for e in events)
assert all(b['tick']-a['tick']>=64 for a,b in zip(events,events[1:]))
png=sorted(frames.glob('*.png'))
assert [x.name for x in png]==[f'{i:04d}.png' for i in range(72)]
hashes=[]
for path in png:
 with Image.open(path) as im:
  assert im.size==(960,540)
  im.verify()
 hashes.append(hashlib.sha256(path.read_bytes()).hexdigest())
assert len(set(hashes))>=40
samples=receipt['samples']
assert len(samples)==72
attack=[r for r in samples if r['clip']=='shoot_rifle' and r['tag_sync'] and r['visible'] and .09<=r['position']<=.35]
idle=[r for r in samples if r['clip']=='stand1' and r['visible'] and r['tag_sync']]
assert attack and idle
for name,row in [('idle',idle[0]),('action',attack[0])]:
 shutil.copy2(png[int(row['frame'])],out/f'{name}.png')
video=out/'Ortnok-Original-Visual-Roundhouse-Ranged-Encounter.mp4'
subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-framerate','12','-i',str(frames/'%04d.png'),'-an','-c:v','libx264','-crf','19','-pix_fmt','yuv420p','-movflags','+faststart',str(video)],check=True)
ff=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-show_format','-of','json',str(video)]))
assert len(ff['streams'])==1 and ff['streams'][0]['codec_type']=='video' and int(ff['streams'][0]['nb_frames'])==72
receipt.update({'verified_actual_png_frames':len(png),'distinct_actual_png_sha256':len(set(hashes)),'chosen_idle_frame':idle[0]['frame'],'chosen_action_frame':attack[0]['frame'],'video_sha256':hashlib.sha256(video.read_bytes()).hexdigest(),'video_duration_s':float(ff['format']['duration']),'audio_streams':0,'source_asset_distribution':'HOLD: original raw GPL assets and GLBs remain temporary; receipt and actual silent rendered frames/video only.'})
(out/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
print('ORTNOK_R006_ACTUAL_NATIVE_MOBILE_CAPTURE_PASS',receipt['video_sha256'],len(png))
