"""Prepare a pinned CC0 animation source offline, leaving the supplied files intact."""
import argparse
from hashlib import sha256
from io import BytesIO
import json
from pathlib import Path
import subprocess
import tarfile
from tempfile import TemporaryDirectory
from zipfile import ZipFile

from source import GLB, external, require

HERE = Path(__file__).resolve().parent
CATALOG = json.loads((HERE / "motion_sources.json").read_text("utf-8"))
ENTRIES = CATALOG["entries"]


def checked(data, expected, label):
    require(sha256(data).hexdigest() == expected, f"Unexpected {label} SHA-256")
    return data


def unpack_meshopt(source, package, node):
    pin = CATALOG["meshoptimizer"]
    require(package, "Supply the pinned meshoptimizer tarball with --decoder")
    data = checked(external(package).read_bytes(), pin["sha256"], "decoder package")
    with tarfile.open(fileobj=BytesIO(data), mode="r:gz") as archive:
        decoder = checked(archive.extractfile(pin["decoder"]).read(), pin["decoder_sha256"], "decoder")
        license_text = checked(archive.extractfile(pin["license_member"]).read(),
                               pin["license_sha256"], "decoder license")
    with TemporaryDirectory(prefix="motion-decode-") as tmp:
        folder = external(tmp)
        (folder / "meshopt_decoder.mjs").write_bytes(decoder)
        (folder / "LICENSE.md").write_bytes(license_text)
        (folder / "decode.mjs").write_bytes((HERE / "decode.mjs").read_bytes())
        return subprocess.run([node, "decode.mjs"], cwd=folder, input=source,
                              stdout=subprocess.PIPE, check=True, timeout=30).stdout


def read_motion(key, data):
    entry = ENTRIES[key]
    model = GLB(checked(data, entry["decoded_sha256"], "prepared motion"))
    require(len(model.clips) == entry["clips"], "Unexpected motion count")
    if "action" in entry:
        require(entry["action"] in model.clips, "Missing expected action")
    return model


def prepare(key, original, decoder=None, node="node"):
    entry = ENTRIES[key]
    collection = CATALOG["collections"][entry["collection"]]
    raw = checked(external(original).read_bytes(), entry["sha256"], "motion source")
    if collection["format"] == "meshopt":
        ready = unpack_meshopt(raw, decoder, node)
    elif collection["format"] == "zip":
        with ZipFile(BytesIO(raw)) as archive:
            checked(archive.read(collection["license_member"]), collection["license_sha256"],
                    "CC0 license")
            ready = archive.read(entry["member"])
    else:
        raise ValueError("Unsupported motion format")
    read_motion(key, ready)
    return ready


def save(key, original, decoder, node, output):
    destination = external(output)
    require(destination.suffix.lower() == ".glb" and not destination.exists(),
            "Choose a new external .glb destination")
    data = prepare(key, original, decoder, node)
    with destination.open("xb") as file:
        file.write(data)
    print(f"PASS prepared {key} | {sha256(data).hexdigest()} | {len(data)} bytes")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("key", choices=sorted(ENTRIES))
    cli.add_argument("--original", type=Path, required=True, help="External original GLB or Standard ZIP")
    cli.add_argument("--decoder", type=Path, help="Original meshoptimizer npm .tgz for compressed clips")
    cli.add_argument("--node", default="node", help="Node.js executable for the compressed format")
    cli.add_argument("--output", type=Path, required=True, help="Unused GLB path outside any checkout")
    options = cli.parse_args()
    try:
        save(**vars(options))
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        cli.exit(1, f"Preparation failed. {error}\n")
