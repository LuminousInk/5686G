"""Build LoneStarPeople.pck from the owner's Texas characters and supply models."""
from argparse import ArgumentParser
from hashlib import sha256
from pathlib import Path
from subprocess import run
from zipfile import ZipFile
import json
import re
import struct

from cook import EXPORT, GODOT, ROOT, resource_ids

NAMESPACE = "texas_people"
ARCHIVES = {
    "PBR Cast 01.zip": "a205c6c73e4a51ee5d6e393390c35eaca221cdc518d940cff9cf6a55d5df399a",
    "PBR Cast 02.zip": "0cd37043aebf15de4ea1f41b8bc7d3a7ae11c6d62776efa87d4f3a543438aa8b",
    "PBR Uniforms 01.zip": "a7354055adbc0d0e23a5c26f4db0b5bd185454c687d23cf5c095750b3112e23b",
    "PBR Uniforms 02.zip": "e4df0346c2acd6ea264880820927f1246e62357644ff23696d19c1bef31802d3",
    "PBR Uniforms 03.zip": "9d038592733837c85dcf2b075450dfdaaa16d377ea3ce9c31632ebddaa5177bf",
    "Props and updates 01.zip": "004ff6d1f43f2316c01be6fb39c9fc1470a2f4cc753821e2e8fe0041b61ede81",
}
UNIFORMS = set("""austin-1 austin-2 carthage-1 baggers-1 baggers-2 bayou-1 carbon-2 choctaw-2
    eden-1 eden-2 pecos-1 pecos-2 patrolmen-1 patrolmen-2 los-1 los-2 lon_star-1 lon_star-2
    rose-1 shale-1 alamo-1 tex_bos-1 tubeheads-2 ironmongers-1 coalition-2 desperados-1
    lodge-1 houston-1""".split())
CIVILIANS = set("""baggers-1 bayou-1 carbon-2 choctaw-2 carthage-1 eden-2 ironmongers-1
    los-1 pecos-1 pecos-2 houston-1 lon_star-2""".split())
PROPS = "ammo cargo water terminal coil scrap abilene alamo austin dyess fort-worth hood vault-25".split()


def carriers(folder, key, row, plan):
    # Keep the archive's original Watch and March clips. Remove only triangles
    # bound to the rifle so a courier can carry a parcel at the existing socket.
    src = json.loads((folder / row["path"]).read_text())
    raw = bytearray((folder / (key + ".bin")).read_bytes())
    joint = src["skins"][0]["joints"].index(next(i for i, node in enumerate(src["nodes"])
                                                   if node.get("name") == "Weapon"))

    def values(k):
        a = src["accessors"][k]
        view = src["bufferViews"][a["bufferView"]]
        code = {5121: "B", 5123: "H", 5125: "I"}[a["componentType"]]
        count = {"VEC4": 4, "SCALAR": 1}[a["type"]] * a["count"]
        off = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        return memoryview(raw)[off:off + struct.calcsize(code) * count].cast(code)
    for mesh in src["meshes"]:
        keep = []
        for p in mesh["primitives"]:
            v = p["attributes"]
            joints, weights = values(v["JOINTS_0"]), values(v["WEIGHTS_0"])
            weapon = {n//4 for n, j in enumerate(joints) if j == joint and weights[n]}
            indices, cursor = values(p["indices"]), 0
            for i in range(0, len(indices), 3):
                if weapon.isdisjoint(indices[i:i+3]):
                    indices[cursor:cursor+3] = indices[i:i+3]
                    cursor += 3
            if cursor:
                src["accessors"][p["indices"]].update(count=cursor, min=[min(indices[:cursor])],
                                                      max=[max(indices[:cursor])])
                keep.append(p)
        mesh["primitives"] = keep
    name = "porter-" + key
    src["buffers"][0]["uri"] = name + ".bin"
    (folder / (name + ".bin")).write_bytes(raw)
    (folder / (name + ".gltf")).write_text(json.dumps(src))
    plan[name] = dict(row, path=name + ".gltf", title="Courier • " + row["title"])


def prepare(source, output):
    work = output / "cook"
    folder = work / NAMESPACE
    stage = output / "stage"
    for directory in (stage / "textures", folder / "fabric"):
        directory.mkdir(exist_ok=True, parents=True)
    plan = {}
    credits = ["LONE STAR   /   People and supplies", "Owner collection • private build",
               "The Texas actors retain their supplied skeletons and clips. Courier variants replace the rifle "
               "with field supplies. The three trucks have separate axles. Geometry has been simplified."]
    notices = set()
    for archive, expected in ARCHIVES.items():
        if sha256((source / archive).read_bytes()).hexdigest() != expected:
            raise ValueError("Changed archive " + archive)
        credits.append(archive + "   SHA-256 " + expected)
        with ZipFile(source / archive) as z:
            if archive.startswith("Props"):
                for k in PROPS:
                    (stage / (k+".glb")).write_bytes(z.read("salvage/fps/props/"+k+".glb"))
                    plan[k] = dict(kind="prop", path=k+".glb", title=k.title(), archive=archive)
                continue
            text = z.read("THIRD_PARTY_NOTICES.md").decode() if "THIRD_PARTY_NOTICES.md" in z.namelist() else ""
            if text:
                notices.add(text)
            for n in sorted(z.namelist()):
                if re.fullmatch(r"textures/[a-z0-9_-]+\.png", n):
                    data = z.read(n)
                    if max(struct.unpack_from(">II", data, 16)) > 2048:
                        raise ValueError("Oversized texture " + n)
                    (stage / n).write_bytes(data)
                    (folder / "fabric" / Path(n).name).write_bytes(data)
                if not re.fullmatch(r"[a-z0-9_-]+\.gltf", n):
                    continue
                k = Path(n).stem
                if "Uniforms" in archive and k not in UNIFORMS:
                    continue
                (stage / n).write_bytes(z.read(n))
                (stage / (k+".bin")).write_bytes(z.read(k+".bin"))
                title = json.loads(z.read(n))["scenes"][0]["name"]
                plan[k] = dict(kind="person", path=n, title=title, archive=archive)
                if k in CIVILIANS:
                    carriers(stage, k, plan[k], plan)
    if not UNIFORMS.issubset(plan):
        raise ValueError("Missing uniform")
    (stage / "plan.json").write_text(json.dumps(plan, indent=2)+"\n")
    (work / "project.godot").write_text(GODOT.replace("lone_kit", NAMESPACE))
    (work / "export_presets.cfg").write_text(EXPORT.replace("lone_kit", NAMESPACE))
    (folder / "root.tscn").write_text('[gd_scene format=3]\n\n[node name="Crew" type="Node3D"]\n')
    (output / "People-Credits.txt").write_text("\n\n".join(credits + sorted(notices))+"\n")
    run(["node", str(Path(__file__).with_name("cast_kit.mjs")), str(stage), str(folder)], check=True)


def main():
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("source", type=Path)
    cli.add_argument("output", type=Path)
    cli.add_argument("--staged", action="store_true")
    cli.add_argument("--godot", default="godot")
    args = cli.parse_args()
    source, output = args.source.resolve(), args.output.resolve()
    if output.is_relative_to(ROOT) or output == source or not source.is_dir():
        cli.error("Keep private artifacts separate from the inputs and repository")
    if not args.staged:
        prepare(source, output)
    work = output / "cook"
    command = [args.godot, "--headless", "--path", str(work)]
    run(command+["--import"], check=True)
    folder = work / NAMESPACE
    for k in json.loads((folder / "index.json").read_text())["models"]:
        if not (folder / "models" / (k+".glb.import")).is_file():
            raise ValueError("Missing import " + k)
    resource_ids(work, NAMESPACE)
    pack = output / "LoneStarPeople.pck"
    run(command+["--export-pack", "Linux", str(pack)], check=True)
    print(pack, pack.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
