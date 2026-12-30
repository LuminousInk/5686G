"""Build or install the two optional world packs in a private models directory."""

import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]


def digest(path: Path) -> str:
    with path.open("rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest()


def verify(path: Path, expected: str) -> None:
    actual = digest(path)
    if expected != actual:
        raise ValueError(f"Unexpected content in {path.name} ({actual})")


def run(command: list[str], folder: Path) -> None:
    result = subprocess.run(command, cwd=folder, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, encoding="utf-8", errors="replace")
    print(result.stdout, end="", flush=True)
    result.check_returncode()
    if re.search(r"SCRIPT ERROR|ERROR:|Parse Error:", result.stdout):
        raise RuntimeError(f"Errors while running {Path(command[0]).name}")


def dependencies(here: Path, scratch: Path, scripts: list[str]) -> None:
    for filename in ["package.json", "package-lock.json", *scripts]:
        shutil.copyfile(here / filename, scratch / filename)
    npm = shutil.which("npm")
    if npm is None:
        raise FileNotFoundError("Install Node and npm for a rebuild, or supply the built PCK.")
    run([npm, "ci", "--ignore-scripts", "--no-audit", "--no-fund"], scratch)


def install(source: Path, destination: Path, godot: str, loader: str, build,
            accepted_source_digests: tuple[str, ...] = ()) -> None:
    """Never replace a working pack with the result of a failed or divergent build."""
    script = (ROOT / "src/world" / loader).read_text(encoding="utf-8")
    pack = re.search(r'const PACK := "(LoneStar[A-Za-z]+\.pck)"', script).group(1)
    expected = re.search(r'const DIGEST := "([a-f0-9]{64})"', script).group(1)
    if destination.resolve().is_relative_to(ROOT):
        raise ValueError("Choose an external LONESTAR_MODELS folder")
    destination.mkdir(exist_ok=True, parents=True)
    with tempfile.TemporaryDirectory(dir=destination) as tmp:
        scratch = Path(tmp)
        native_source = source.suffix.lower() == ".pck" and source.is_file()
        if native_source:
            model = scratch / pack
            shutil.copyfile(source, model)
        else:
            model = build(source, scratch, godot)
        actual = digest(model)
        # Only explicitly accepted, already complete native PCKs may use an older digest.
        allowed = (expected, *accepted_source_digests) if native_source else (expected,)
        if actual not in allowed:
            raise ValueError(f"Unexpected content in {model.name} ({actual})")
        os.replace(model, destination / pack)
    print(f"Installed {destination / pack}  {actual}")
