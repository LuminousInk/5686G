from pathlib import Path
from PIL import Image
import sys, zipfile, hashlib
b=Path(sys.argv[1]);p=b/'Big-Guy.zip'
assert hashlib.sha256(p.read_bytes()).hexdigest()=='fdc32dabfd1a8fa09e4d4d28234280b2b0356d0b4e67b2ee5f170a3d9d0a1dc2'
with zipfile.ZipFile(p) as z:
 for n in ('game muscle guy.blend','final texture.png','final normal.png','final specularity.png'):
  (b/n).write_bytes(z.read(n))
for n in ('final texture.png','final normal.png','final specularity.png'):
 p=b/n;i=Image.open(p)
 if max(i.size)>2048:i.thumbnail((2048,2048),Image.Resampling.LANCZOS)
 i.save(b/(p.stem+'-mobile.png'))
