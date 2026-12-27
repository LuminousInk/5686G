from pathlib import Path
import re
p=Path('src');files=sorted((p/'assets/characters').glob('*rocketbox-existing_*.png.import'))
assert len(files)==10,len(files)
for f in files:
 s=f.read_text()
 assert s.count('compress/mode=0')==1 and s.count('process/size_limit=0')==1
 old=re.search(r'^path="res://\.godot/imported/([^"]+)"$',s,flags=re.M); assert old,f
 s=s.replace('compress/mode=0','compress/mode=2',1).replace('process/size_limit=0','process/size_limit=1024',1);f.write_text(s)
 c=p/'.godot/imported'/old.group(1);c.unlink(missing_ok=True);c.with_suffix('.md5').unlink(missing_ok=True)
