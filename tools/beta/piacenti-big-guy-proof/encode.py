import json,subprocess
from pathlib import Path
b=Path('bigguy-receipt');r=json.loads((b/'receipt.json').read_text());parts=[]
for j,a in enumerate(r['captured_clips']):
 dest=b/f'{j:02}-{a["folder"]}.mp4';name=a['name']
 vf=f"fps=24,drawtext=text='{name}':fontcolor=white:fontsize=25:box=1:boxcolor=black@0.6:x=(w-tw)/2:y=20,format=yuv420p"
 subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-framerate',str(a['sample_fps']),'-i',str(b/a['folder']/'%04d.png'),'-frames:v',str(round(a['duration']*24)),'-vf',vf,'-c:v','libx264','-crf','18','-an',str(dest)],check=True);parts.append(dest)
(b/'concat.txt').write_text(''.join(f"file '{p.resolve()}'\n" for p in parts))
subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-f','concat','-safe','0','-i',str(b/'concat.txt'),'-c','copy','-movflags','+faststart',str(b/'Big-Guy-Original-Actions.mp4')],check=True)
