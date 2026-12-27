"""Validate actual Ortnok game capture and create allowlisted silent deliverables."""
from pathlib import Path
import hashlib,json,subprocess,sys,shutil
from PIL import Image
import numpy as np
frames,out,stage=map(Path,sys.argv[1:4])
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
source=json.loads(Path(__file__).with_name('source_manifest.json').read_text())
decode=json.loads((stage/'decode-proof.json').read_text())
exp=json.loads((out/'ortnok-converter-death2.log').read_text().strip().splitlines()[-1])
common=json.loads((out/'common-source-proof.json').read_text());assert common['common_source_frames']==23 and common['common_geometry_morph_normal_and_timing_arrays_exact']
assert 'ORTNOK_R005_EXISTING_EVENT_RESULT passed=19 failed=0' in (out/'existing-event.log').read_text()
r=json.loads((frames/'mutant_capture_receipt.json').read_text())
pose_lines=[x for x in (out/'source-pose.log').read_text().splitlines() if x.startswith('NATIVE_EXACT_POSE_PASS ')]
assert len(pose_lines)==1
pose=json.loads(pose_lines[0].split(' ',1)[1])
assert pose['actual_mesh_frame_samples_including_loop_boundary']==116 and pose['unique_source_frames']==54 and pose['targets_each']==53 and pose['max_source_position_error_m']<.00005
assert 'ORTNOK_R005_VISUAL_RESULT passed=16 failed=0' in (out/'optional-native.log').read_text()
assert decode['source_pins']==source['files'] and exp['output_sha256']==sha(stage/'Ortnok-Medium-Source-CombatSamples-Death2.glb')==r['source_glb_sha256']==r['expected_converted_glb_sha256']
assert r['status']=='PASS' and not r['headless_input_proof'] and r['actual_rendered_frames']==144 and r['renderer']=='mobile' and r['gpu'] and r['frames']==144 and r['fps']==12 and r['resolution']==[960,540]
assert r['source_hit_clip_missing'] and r['nonfatal_stagger_state_observed'] and r['attack_body_clip_observed'] and r['death_clip_observed'] and r['idle_clip_observed'] and r['run_alias_walk0_observed'] and r['corpse_cleanup_observed']
assert r['actual_death_root_samples']>=3 and r['actual_death_root_peak_m']>.1 and r['actual_death_root_error_m']<.00001
assert r['native_clip_durations_tracks_loop']['death2']['tracks']==107 and r['native_clip_durations_tracks_loop']['dead2']['tracks']==107 and r['native_clip_durations_tracks_loop']['shoot_melee']['tracks']==106
assert r['morph_targets_per_mesh']=={'body':53,'head':53} and r['triangles']==1222
assert r['actual_hp_after_each_player_touch'][0]>0 and r['actual_hp_after_each_player_touch'][1]==0 and r['actual_enemy_hp_removed']==55
files=sorted(frames.glob('*.png'))
assert [f.name for f in files]==[f'{k:04d}.png' for k in range(144)]
hashes=[]
for f in files:
 with Image.open(f) as im:
  assert im.size==(960,540) and np.std(np.asarray(im.convert("RGB")))>4
 hashes.append(sha(f))
active_end=min(len(hashes),r["death_frame"]+16)
# Unchanged idle tail after corpse cleanup is legitimate; require distinct actual frames through the full observed source action/collapse interval.
assert active_end>42 and len(set(hashes[:active_end]))>=int(active_end*.7)
video=out/'Ortnok-Death2-Adapted-Roundhouse-Encounter.mp4'
subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-framerate','12','-i',str(frames/'%04d.png'),'-c:v','libx264','-crf','20','-pix_fmt','yuv420p','-an','-movflags','+faststart',str(video)],check=True)
front=out/'approach.png';shutil.copyfile(frames/'0024.png',front)
collapse=out/'collapse.png';shutil.copyfile(frames/f'{min(143,r["death_frame"]+7):04d}.png',collapse)
streams=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',str(video)]))['streams']
assert len(streams)==1 and streams[0]['codec_type']=='video'
receipt={'status':'PASS_NATIVE_MOBILE_OPTIONAL_VISUAL_ENCOUNTER','base_world_source_head':'8193726b47473f1fde3f9f27f938aefec39c6110','visual_only_patch_sha256':sha(Path(__file__).with_name('ortnok-visual-only.patch')),'source':source,'source_decode':decode,'source_export':exp,'native_source_pose':pose,'native_optional_visual_witness':{'passed':16,'failed':0,'scope':'exact adapted and prior source-only Ortnok, canonical fallback; Big Guy source reconstruction deliberately excluded. Prior separate local 17+5+5 not relabeled hosted.'},'native_existing_event_witness':{'passed':19,'failed':0},'source_common_exact_parity':common,'r005_visual_only_patch_sha256':sha(Path(__file__).with_name('ortnok-r005-visual-only.patch')),'native_game_capture':r,'actual_frame_sha256':hashes,'unique_frame_hashes':len(set(hashes)),'active_frame_count':active_end,'active_unique_frame_hashes':len(set(hashes[:active_end])),'approach_sha256':sha(front),'collapse_sha256':sha(collapse),'video_sha256':sha(video),'video_stream':streams[0],'license':'GPL2 source obligations, actual rendered diagnostic only, no source mesh distribution','scope':'Existing virtual game events and exact source animation mapping; no authored hit animation/graphic impact or contact proof, no APK release, no physical Android-device performance or whole-level art claim.'}
(out/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
