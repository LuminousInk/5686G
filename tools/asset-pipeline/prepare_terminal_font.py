"""Install the optional OFL terminal face. The UI falls back to Godot's default font."""
from pathlib import Path
import hashlib
import io
import tarfile
import urllib.request

URL = "https://registry.npmjs.org/@fontsource/share-tech-mono/-/share-tech-mono-6.0.0.tgz"
SHA = "0cabed21e2509c477d16e2e2b9eccf0769da71d02e22201ffe46c38d136c9b4a"
OUTPUT = Path(__file__).resolve().parents[2] / "src/archive/ui"

raw = urllib.request.urlopen(URL,timeout=60).read()
if hashlib.sha256(raw).hexdigest() != SHA:
    raise SystemExit("Font package does not match its pinned hash")
OUTPUT.mkdir(parents=True,exist_ok=True)
with tarfile.open(fileobj=io.BytesIO(raw)) as pack:
    for source,target in (("files/share-tech-mono-latin-400-normal.woff2","terminal.woff2"),("LICENSE","LICENSE.txt")):
        (OUTPUT/target).write_bytes(pack.extractfile("package/"+source).read())
print("Share Tech Mono ready. Credit: Carrois Apostrophe, SIL Open Font License 1.1")
