"""Download only pinned Microsoft Rocketbox source assets. Use an external cache."""
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha1
import json
from pathlib import Path
import subprocess
import sys

SOURCES = json.loads(Path(__file__).with_name("sources.json").read_text())
BASE = "https://raw.githubusercontent.com/microsoft/Microsoft-Rocketbox/" + SOURCES["commit"] + "/"


def fetch(cache: Path, local: str) -> None:
    remote, size, blob = SOURCES["files"][local]
    path = cache / local
    path.parent.mkdir(parents=True, exist_ok=True)
    for trial in range(2):
        if path.is_file():
            raw = path.read_bytes()
            if len(raw) == size and sha1(f"blob {size}\0".encode() + raw).hexdigest() == blob:
                return
        tmp = path.with_suffix(".download")
        subprocess.run(["curl", "-fsSL", "--retry", "3", "--max-time", "90", BASE + remote, "-o", str(tmp)], check=True)
        raw = tmp.read_bytes()
        if len(raw) == size and sha1(f"blob {size}\0".encode() + raw).hexdigest() == blob:
            tmp.replace(path)
            print("Pinned", local, flush=True)
            return
        tmp.unlink()
    raise RuntimeError(f"Unexpected bytes in {remote}")


def main():
    cache = Path(sys.argv[1]).resolve()
    selected = sys.argv[2:]
    names = [name for name in SOURCES["files"] if not selected or name.split("/")[0] in selected or name=="LICENSE.md"]
    with ThreadPoolExecutor(max_workers=2) as pool:
        list(pool.map(lambda name: fetch(cache, name), names))
    print("Verified", len(names), "source files")


if __name__ == "__main__":
    main()
