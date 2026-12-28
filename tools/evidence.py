"""Hash render inputs and output PNGs to detect stale budget evidence."""
from hashlib import sha256
from pathlib import Path


def inputs():
    digest = sha256()
    for root in ("assets/materials", "src", "content/zones", "content/assets"):
        for path in sorted(Path(root).rglob("*")):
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
    # Phase 2 captured main.tscn directly before the desktop bootstrap.
    # Preserve its exact settings bytes and fail on any change outside the
    # application bootstrap and the new window configuration.
    snapshot = Path("artifacts/yard/project.godot.snapshot").read_bytes()
    current = Path("src/project.godot").read_bytes()
    def shared_settings(data):
        section = b""
        result = []
        for line in data.splitlines():
            if line.startswith(b"["):
                section = line
            if section == b"[display]" or line.startswith((
                    b"run/main_scene=", b"config/use_custom_user_dir=",
                    b"config/custom_user_dir_name=", b"boot_splash/bg_color=")):
                continue
            if line.strip():
                result.append((section, line))
        return sorted(result)
    if shared_settings(snapshot) != shared_settings(current):
        raise ValueError("Archived environment settings have changed")
    digest.update(snapshot)
    # The Phase 2 report predates the later interactive controller. Preserve its
    # exact controller bytes as historical evidence; inputs() separately hashes
    # the live controller for each new gameplay renderer report.
    for path in map(Path,["src/main.tscn","artifacts/yard/fps_controller.gd.snapshot"]):
        digest.update(path.read_bytes())
    return digest.hexdigest()
