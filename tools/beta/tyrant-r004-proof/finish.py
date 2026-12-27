import hashlib,json,pathlib,subprocess,sys
p=pathlib.Path(sys.argv[1]);out=pathlib.Path(sys.argv[2]);proof=pathlib.Path(sys.argv[3]);attr=pathlib.Path(sys.argv[4]);mat=pathlib.Path(sys.argv[5])
H=lambda f: hashlib.sha256(f.read_bytes()).hexdigest()
r=json.loads((p/"capture_receipt.json").read_text())
assert r["status"]=="ACTUAL_TYRANT_SOURCE_MATERIAL_ONLY_R004_MOBILE_CAPTURE_PASS_ART_REVIEW_PENDING"
assert r["prior_native_pose_witness_sha256"]==H(proof)
assert r["native_variant_material_tangent_role_proof_sha256"]==H(mat) and r["all101_prior_native_pose_hashes_AABB_and_camera_match"] is True
assert [c["source_role"] for c in r["clips"]]==["stand","walk","run","attack","die"]
assert [c["frame_count"] for c in r["clips"]]==[48,12,4,6,31]
assert r["native_import"]=="GLTFDocument runtime generate_scene(state,120,false,false)"
parts=[]
for c in r["clips"]:
 n=c["source_role"]
 for i,f in enumerate(c["frames"]):
  assert f["file"]==f"{n}/f{i:03d}.png" and H(p/f["file"])==f["sha256"]
 dest=out/(n+".mp4"); label="Original "+n
 vf=f"drawtext=fontfile=/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf:text='{label}':fontcolor=white:fontsize=19:x=12:y=12:box=1:boxcolor=black@0.65,drawtext=fontfile=/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf:text='Unvanquished Tyrant | McCarthy / Gapchych / Gregstein | CC BY-SA 4.0':fontcolor=white:fontsize=12:x=10:y=h-th-9:box=1:boxcolor=black@0.7"
 subprocess.run(["ffmpeg","-v","error","-framerate","12","-i",str(p/n/"f%03d.png"),"-vf",vf,"-c:v","libx264","-crf","18","-pix_fmt","yuv420p","-an",str(dest)],check=True)
 parts.append(dest)
(out/"concat.txt").write_text("".join("file '"+x.name+"'\n" for x in parts))
video=out/"Tyrant-R004-Original-Source-Actions.mp4"
subprocess.run(["ffmpeg","-v","error","-f","concat","-safe","0","-i",str(out/"concat.txt"),"-c","copy","-movflags","+faststart",str(video)],check=True)
(out/"front.png").write_bytes((p/"stand"/"f000.png").read_bytes())
r["video_sha256"]=H(video);r["front_sha256"]=H(out/"front.png");r["native_pose_proof"]=json.loads(proof.read_text());r["attribution"]=json.loads(attr.read_text());r["native_material_proof"]=json.loads(mat.read_text())
(out/"receipt.json").write_text(json.dumps(r,indent=2))
