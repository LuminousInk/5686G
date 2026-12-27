"""Standard public pinned GitHub raw source; exact six file pins only."""
from pathlib import Path
import hashlib,json,sys,urllib.request
m=json.loads(Path(__file__).with_name('source_manifest.json').read_text())
p=Path(sys.argv[1]);p.mkdir(parents=True,exist_ok=False)
for name,h in m['files'].items():
 with urllib.request.urlopen(m['official_base']+name,timeout=60) as r:
  b=r.read(4_000_001)
 assert len(b)<=4_000_000 and hashlib.sha256(b).hexdigest()==h,name
 (p/name).write_bytes(b)
 print(name,h,len(b))
