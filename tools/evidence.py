"""Hash render inputs and output PNGs to detect stale budget evidence."""
from hashlib import sha256
from pathlib import Path


def inputs():
    digest = sha256()
    for root in ("assets/materials", "src", "content/zones"):
        for path in sorted(Path(root).rglob("*")):
            if root == "content/zones" and not (path.name.startswith("roundhouse") or path.name=="i35_corridor.json"):
                continue
            if not path.is_file() or ".godot" in path.parts or "tests" in path.parts:
                continue
            if path.suffix in {".uid",".import"}:
                continue
            digest.update(str(path).encode() + b"\0")
            digest.update(sha256(path.read_bytes()).digest())
    return digest.hexdigest()


def pngs(folder):
    return {p.name:sha256(p.read_bytes()).hexdigest() for p in sorted(folder.glob("*.png"))}


def yard_inputs():
    """Stable Phase 2 environment inputs, independent of the interactive layer."""
    digest = sha256()
    for root in ("assets/materials","src/architecture","src/rendering","content/zones"):
        for path in sorted(Path(root).rglob("*")):
            if root == "content/zones" and not path.name.startswith("roundhouse"):
                continue
            if path.is_file() and path.suffix not in {".uid",".import"}:
                digest.update(str(path).encode() + b"\0" + sha256(path.read_bytes()).digest())
    for path in map(Path,["src/project.godot","src/main.tscn","src/gameplay/fps_controller.gd"]):
        digest.update(path.read_bytes())
    return digest.hexdigest()
