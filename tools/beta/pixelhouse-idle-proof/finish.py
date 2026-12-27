import hashlib,json,pathlib,sys
from PIL import Image,ImageDraw,ImageFont
p=pathlib.Path(sys.argv[1]); out=pathlib.Path(sys.argv[2]);out.mkdir(exist_ok=False)
r=json.loads((p/"capture_receipt.json").read_text())
assert r["status"]=="ACTUAL_NATIVE_FIVE_SOURCE_RETARGET_STATIC_POSE_VISUAL_WITNESS_ART_REVIEW_PENDING"
assert r["no_interpolation_no_animation_export"] is True and r["same_comparison_camera_for_all_six"] is True
names=["original-walk0.png"]+[f"retarget-idle-attack-pose{i:02d}.png" for i in range(5)]
assert [x["file"] for x in r["actual_frames"]]==names
for x in r["actual_frames"]:assert hashlib.sha256((p/x["file"]).read_bytes()).hexdigest()==x["sha256"]
img=Image.new("RGB",(1280,1125),(21,24,29));d=ImageDraw.Draw(img)
font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",22)
small=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",16)
d.text((18,14),"Pixelhouse original body · Quaternius authored Idle_Attack upper-body retarget · 5 exact samples",font=font,fill="white")
for i,n in enumerate(names):
 x=8+(i%2)*640;y=55+(i//2)*350
 im=Image.open(p/n).convert("RGB");assert im.size==(640,480)
 im.thumbnail((600,310),Image.Resampling.LANCZOS)
 img.paste(im,(x+(608-im.width)//2,y+25))
 d.text((x+10,y),("Original walk0 control" if i==0 else f"Donor Idle_Attack source pose {i-1}"),font=small,fill="white")
d.text((18,1103),"Source diagnostic only · CC BY 3.0 Pixelhouse + CC0 Quaternius · no full animation or game export",font=small,fill=(190,195,200))
f=out/"Pixelhouse-Original-Idle-Attack-Pose-Comparison.png";img.save(f)
r["comparison_sha256"]=hashlib.sha256(f.read_bytes()).hexdigest()
r["attribution"]={"target":"Pixelhouse team, https://opengameart.org/content/zombie CC BY 3.0","donor":"Quaternius, https://quaternius.com/packs/zombieapocalypsekit.html CC0","changes":"Five source-driven upper-body retarget poses; original lower body/rig/texture held. Six actual stills, not a generated animation."}
(out/"receipt.json").write_text(json.dumps(r,indent=2))
