import json,hashlib,pathlib,subprocess,sys
p=pathlib.Path(sys.argv[1]);out=pathlib.Path(sys.argv[2]);out.mkdir(exist_ok=False)
H=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
r=json.loads((p/"capture_receipt.json").read_text())
assert r["status"]=="ACTUAL_NATIVE_ORIGINAL_THREE_CLIPS_UPRIGHT_FRAME_CAPTURE_PASS_ART_REVIEW_PENDING"
assert [c["source_role"] for c in r["clips"]]==["walk","fury","dead"]
parts=[]
for c in r["clips"]:
 n=c["source_role"]
 for frame in c["frames"]:assert H(p/frame["file"])==frame["sha256"]
 assert c["triangles"]==3574 and c["bones"]==57 and c["changed_bones_midpoint"]==57
 assert len(set(f["sha256"] for f in c["frames"]))>2
 dest=out/(n+".mp4")
 label={"walk":"Original walk","fury":"Original fury","dead":"Original dead"}[n]
 subprocess.run(["ffmpeg","-v","error","-framerate","12","-i",str(p/n/"f%03d.png"),"-vf",f"drawtext=fontfile=/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf:text='{label}':fontcolor=white:fontsize=19:x=12:y=12:box=1:boxcolor=black@0.65","-c:v","libx264","-crf","18","-pix_fmt","yuv420p","-an",str(dest)],check=True)
 parts.append(dest)
(out/"concat.txt").write_text("".join("file '"+x.name+"'\n" for x in parts))
subprocess.run(["ffmpeg","-v","error","-f","concat","-safe","0","-i",str(out/"concat.txt"),"-c","copy","-movflags","+faststart",str(out/"Pixelhouse-Original-Three-Clips.mp4")],check=True)
(out/"walk-front.png").write_bytes((p/"walk"/"f000.png").read_bytes())
r["video_sha256"]=H(out/"Pixelhouse-Original-Three-Clips.mp4");r["front_sha256"]=H(out/"walk-front.png")
r["scope"]="Original source geometry, native three author animation takes, diagnostic diffuse alias, no game/phone or source shader equivalence claim."
(out/"receipt.json").write_text(json.dumps(r,indent=2))
