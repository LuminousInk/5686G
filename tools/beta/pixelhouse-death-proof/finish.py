import hashlib,json,pathlib,subprocess,sys
from PIL import Image,ImageDraw,ImageFont
p=pathlib.Path(sys.argv[1]); o=pathlib.Path(sys.argv[2]); o.mkdir()
r=json.loads((p/"capture_receipt.json").read_text())
assert r["status"]=="ACTUAL_NATIVE_ORIGINAL_DEAD_FIXED_WORLD_UP_CAPTURE_ART_REVIEW_PENDING"
assert r["video_frame_count"]==51 and r["video_fps"]==12 and r["all_51_prior_native_geometry_hashes_exact"] is True
assert r["no_model_pose_rotation_or_root_offset"] is True
assert len(r["frames"])==52
for i,x in enumerate(r["frames"]):
 assert x["file"]==(f"f{i:03d}.png" if i<51 else "terminal_exact.png")
 assert hashlib.sha256((p/x["file"]).read_bytes()).hexdigest()==x["sha256"]
v=o/"Pixelhouse-Original-Death-Fixed-World-Up.mp4"
subprocess.run(["ffmpeg","-hide_banner","-loglevel","error","-framerate","12","-i",str(p/"f%03d.png"),"-frames:v","51","-c:v","libx264","-pix_fmt","yuv420p","-crf","17","-movflags","+faststart","-an",str(v)],check=True)
r["actual_mp4_sha256"]=hashlib.sha256(v.read_bytes()).hexdigest()
img=Image.new("RGB",(1280,790),(18,21,25)); d=ImageDraw.Draw(img)
font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",23)
small=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",17)
d.text((18,10),"Original Pixelhouse death animation • actual native world-up side view",font=font,fill="white")
for i,n in enumerate([0,36,40,44,48,51]):
 x=(i%3)*426; y=55+(i//3)*355
 row=r["frames"][n]; im=Image.open(p/row["file"]).convert("RGB"); im.thumbnail((418,314))
 img.paste(im,(x+4,y+25));d.text((x+10,y),f'{row["source_time"]:.3f}s'+(" • exact terminal" if n==51 else ""),font=small,fill="white")
d.text((18,765),"Original CC BY 3.0 Pixelhouse • no generated motion • not gameplay",font=small,fill=(190,195,200))
f=o/"Pixelhouse-Original-Death-Comparison.png";img.save(f)
r["actual_comparison_sha256"]=hashlib.sha256(f.read_bytes()).hexdigest()
(o/"receipt.json").write_text(json.dumps(r,indent=2))
