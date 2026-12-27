"""Validate actual hosted source-only bare A/B frames, fresh native witness, and encode exact separate authored grids. No source binary output."""
import hashlib,json,subprocess,sys,shutil
from pathlib import Path
from PIL import Image
SRC="91610fd37b0dbce7556759fe8039920e3643d2469029d85e7923ba32a22edddd"
PROOF="69aaf4fa1269c6821f83132671524aa4913ab333e3758704e4a4e9c5da3c8dd5"
LOCAL="3ed42a68739e74277326a41c9e89589a75b61bbe4d506010621339a8de462185"
ADAPT="0b10546f27d2bbb101f45a0617a4b2083cc93319d6424548cd8a44604c0b1e02"
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
capture=Path(sys.argv[1]);fresh=Path(sys.argv[2]);proof=Path(sys.argv[3]);out=Path(sys.argv[4])
assert capture.is_dir() and fresh.is_file() and sha(proof)==PROOF and not out.exists()
out.mkdir(parents=True)
native=json.loads(next(x.split(" ",1)[1] for x in fresh.read_text().splitlines() if x.startswith("BARE_ALL_CLIPS_FIXED_PLANE_NATIVE_PASS ")))
assert native["status"]=="ACTUAL_BARE_SOURCE_ONLY_FIXED_PLANE_TECHNICAL_PASS_ART_HOLD" and native["source_glb_sha256"]==SRC and native["source_proof_sha256"]==PROOF
assert native["samples"]==111 and native["actual_vertex_pose_samples"]==73371 and native["source_keys"]==58 and native["source_midpoints"]==53
assert native["all106_source_tracks_exact"] and native["source_material_geometry_unchanged"] and native["private_library_isolated"] and native["exact_extra_visual_y_track_only"] and native["source_animation_duration_unchanged"]
assert native["max_source_local_vertex_difference_m"]<=2e-6 and native["max_world_translation_difference_m"]<=3e-6 and native["max_morph_weight_difference"]<=1e-6 and native["adapted_native_min_y"]>=-3e-6
assert not native["ground_collision_verified"] and not native["whole_art_verified"]
assert [(x["name"],x["vertices"],x["triangles"],x["morph_targets"],x["diffuse_dimensions"]) for x in native["native_meshes"]]==[("body",549,784,53,[512,512]),("head",112,172,53,[512,512])]
r=json.loads((capture/"receipt.json").read_text());p=json.loads(proof.read_text());assert r["status"]=="ACTUAL_BARE_ORIGINAL_VS_UPWARD_ONLY_GRAPHICAL_CAPTURE_ART_HOLD"
assert r["source_glb_sha256"]==SRC and r["source_floor_proof_sha256"]==PROOF and r["prior_actual_native_proof_sha256"]==LOCAL and r["adapter_sha256"]==ADAPT and r["renderer"]=="mobile" and r["resolution"]==[1100,720]
assert r["actual_frames"]==len(r["captures"])==48 and r["terminal_hold_frames_added"]==0 and r["exact_original_source_timing"] and r["source_geometry_morph_uv_texture_unchanged"] and r["same_orthographic_camera_light_scale"] and r["no_art_approval"] and r["fixed_plane_no_physics"]
expected_files=[];video_rows=[]
for clip,count,fps in [("walk0",17,22),("death1",31,18)]:
 rows=[x for x in r["captures"] if x["clip"]==clip]
 assert len(rows)==count
 for i,row in enumerate(rows):
  ref=p["clips"][clip]["keys"][i];name=f"{clip}-{i:03d}.png";f=capture/name
  assert row["file"]==name and row["source_key_index"]==i and row["source_frame"]==ref["frame"] and abs(row["source_time_s"]-ref["time_s"])<1e-7 and row["source_fps"]==fps
  assert row["original_y"]==0 and abs(row["adapted_y"]-ref["offset_y_m"])<2e-6 and sha(f)==row["sha256"]
  with Image.open(f) as im:assert im.size==(1100,720);im.verify()
  expected_files.append(name)
 assert len({row["sha256"] for row in rows})>count//2
 vid=out/f"Ortnok-Bare-{clip}-Original-v-Upward-Only.mp4"
 subprocess.run(["ffmpeg","-v","error","-nostdin","-framerate",str(fps),"-start_number","0","-i",str(capture/f"{clip}-%03d.png"),"-frames:v",str(count),"-an","-c:v","libx264","-pix_fmt","yuv420p","-movflags","+faststart",str(vid)],check=True,timeout=90)
 stream=json.loads(subprocess.check_output(["ffprobe","-v","error","-select_streams","v:0","-show_entries","stream=width,height,nb_frames,r_frame_rate,duration","-of","json",str(vid)],timeout=30))["streams"][0]
 assert stream["width"]==1100 and stream["height"]==720 and int(stream["nb_frames"])==count and stream["r_frame_rate"]==f"{fps}/1"
 video_rows.append({"clip":clip,"file":vid.name,"sha256":sha(vid),"source_key_count":count,"nominal_source_fps":fps,"source_span_s":p["clips"][clip]["source_duration_s"],"container_frame_count":count,"container_duration_s":float(stream["duration"]),"terminal_editorial_hold_frames":0,"note":"Each exact original key shown once; loop closure or final endpoint takes one video frame. No retiming or generated inbetween."})
assert sorted(f.name for f in capture.glob("*.png"))==sorted(expected_files)
# Only a derivative contact sheet of actual native frames. No synthetic image.
picks=["walk0-000","walk0-003","walk0-010","death1-006","death1-015","death1-030"]
contact=Image.new("RGB",(1650,720))
for i,k in enumerate(picks):
 with Image.open(capture/(k+".png")) as im:contact.paste(im.convert("RGB").resize((550,360),Image.Resampling.LANCZOS),(i%3*550,i//3*360))
contact.save(out/"contact.png")
shutil.copyfile(capture/"death1-030.png",out/"terminal.png")
r["fresh_hosted_native_witness_sha256"]=sha(fresh);r["fresh_hosted_native_witness"]=native;r["review_videos"]=video_rows
r["review_contact_sha256"]=sha(out/"contact.png");r["terminal_actual_png_sha256"]=sha(out/"terminal.png")
r["distribution_scope"]="Rendered original source diagnostic only; no original GPL source or derived model binary artifact; author/source/license metadata retained, distribution HOLD for game assets."
(out/"receipt.json").write_text(json.dumps(r,indent=2)+"\n")
print(json.dumps({"status":"ACTUAL_BARE_AB_REVIEW_ARTIFACTS_VERIFIED_ART_HOLD","frames":48,"fresh_native_samples":111,"actual_vertex_pose_samples":73371,"review_videos":video_rows,"receipt_sha256":sha(out/"receipt.json")}))
