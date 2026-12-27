import hashlib,json,pathlib,subprocess,sys
p=pathlib.Path(sys.argv[1]);out=pathlib.Path(sys.argv[2]);out.mkdir(exist_ok=False)
H=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
r=json.loads((p/"capture_receipt.json").read_text())
assert r["status"]=="ACTUAL_NATIVE_51_ORIGINAL_SOURCE_KEY_RETARGET_VISUAL_FILM_WITNESS_ART_REVIEW_PENDING" and r["exact_51_original_authored_source_key_samples"] and r["terminal_sample_once"] and r["no_interpolation_no_animation_export"]
assert r["film_fps"]==30 and r["film_frame_count"]==51
assert len(r["actual_frames"])==52
for f in r["actual_frames"]:assert H(p/f["file"])==f["sha256"]
assert sorted(x.name for x in (p/"frames").iterdir())==[f"f{i:03d}.png" for i in range(51)]
v=out/"Pixelhouse-51-Original-Source-Key-Attack.mp4"
vf="drawtext=fontfile=/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf:text='51 original source key poses':fontcolor=white:fontsize=18:x=12:y=12:box=1:boxcolor=black@0.7,drawtext=fontfile=/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf:text='Pixelhouse CC BY 3.0 | Quaternius CC0 | upper-body retarget diagnostic':fontcolor=white:fontsize=12:x=8:y=h-th-9:box=1:boxcolor=black@0.7"
subprocess.run(["ffmpeg","-v","error","-framerate","30","-i",str(p/"frames/f%03d.png"),"-vf",vf,"-c:v","libx264","-crf","18","-pix_fmt","yuv420p","-an","-movflags","+faststart",str(v)],check=True)
r["actual_video_sha256"]=H(v)
(out/"original-walk0.png").write_bytes((p/"original-walk0.png").read_bytes())
r["attribution"]={"target":"Pixelhouse original character, CC BY 3.0 https://opengameart.org/content/zombie","donor":"Quaternius Zombie Apocalypse Kit, CC0 https://quaternius.com/packs/zombieapocalypsekit.html","scope":"51 exact source-key upper-body poses with fixed original lower body, no interpolation or game animation export."}
(out/"receipt.json").write_text(json.dumps(r,indent=2))
