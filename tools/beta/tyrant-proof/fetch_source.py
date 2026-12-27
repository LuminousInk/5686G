"""Read exact official three public source files; one bounded attempt each."""
import hashlib,json,sys,urllib.request
from pathlib import Path
m=json.loads(Path(__file__).with_name("source_manifest.json").read_text())
out=Path(sys.argv[1]);out.mkdir(parents=True,exist_ok=False)
for name,expected in m["files"].items():
    assert Path(name).name==name
    with urllib.request.urlopen(m["official_base"]+name,timeout=60) as response:
        raw=response.read(expected["bytes"]+1)
    assert len(raw)==expected["bytes"],name
    assert hashlib.sha256(raw).hexdigest()==expected["sha256"],name
    assert hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()==expected["git_blob"],name
    (out/name).write_bytes(raw)
    print(json.dumps({"name":name,**expected}))
