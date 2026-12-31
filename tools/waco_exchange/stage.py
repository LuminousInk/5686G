"""Mount verified North Corridor art in an isolated export. Never edit zone records."""
import argparse
import hashlib
import json
import os
import posixpath
from pathlib import Path
import re
import shutil
import sys
import subprocess
import tempfile

from checksums import checksums, provider

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import world_intake

# These exact native pickups reuse the same checksum-bound CC0 models.
# Keep unrelated consumers of a shared archive path outside the install.
SHARED_SALVAGE = {
    "eden_governor_toolbox": "LS-6903686B3A",
    "eden_governor_board": "LS-CBDF58DC61",
    "trinity_wash_transponder": "LS-CBDF58DC61",
    "tin_wing_siphon_kit": "LS-6903686B3A",
    "tin_wing_rim": "LS-05E05DF8C6",
    "abbott_returns": "LS-9C39454851",
    "rinse_last_sample": "LS-C64C02443B",
}

# These are the original Iron bodies, including the two older DFW groups.
# The Metroplex district pickups live on separate, persistent zone bodies.
IRON = {
    "waco_bridge": (57, ("exchange_", "strip_", "evac_")),
    "fort_hood": (30, ("relay_", "triage_")),
    "dealey": (34, ("payroll_", "approach_", "press_", "handoff_")),
    "stockyards": (52, ("brass_", "syndicate_", "clinic_", "roll_", "freight_")),
}
SINGLE_ROLES = {"fort_hood_t51_pool_05", "stockyards_counter_06", "stockyards_counter_18"}


def load(path):
    return json.loads(path.read_text(encoding="utf-8"))


def public_models(source):
    for name, digest in checksums("models").items():
        label = provider(name)
        scope = "" if name in ("derelict-railcar", "wooden-crate") else "north:"
        code = "LS-" + hashlib.sha256((scope + label).encode()).hexdigest()[:10].upper()
        yield code, source / (name + ".glb"), label, digest


def iron_roles(entries, manifest, public=(), public_only=False):
    """Validate the export against the checkout, not just a provider or prefix."""
    roles = {}
    refs = load(ROOT / "content/assets/archive_manifest.json")["references"]
    for sector, (count, prefixes) in IRON.items():
        zone = load(ROOT / "content/zones" / (sector + ".json"))
        group = {r["instance_id"]: r for r in zone["objects"]
                 if r["id"].startswith(prefixes) or r["instance_id"] in SINGLE_ROLES}
        if len(group) != count:
            raise ValueError("Review changed Iron roster " + sector)
        roles.update(group)
    if public_only:
        roles = {key: row for key, row in roles.items() if row["ls_tag"] in public}
    codes = {row["ls_tag"] for row in roles.values()} | set(public)
    seen = set()
    for path, rows in entries.items():
        for row in rows:
            key = row["instance_id"]
            # lookup() also tries the LS reference when a different direct
            # path is absent. Such a consumer would escape the sharing check.
            if row["ls_tag"] in codes and path != f"res://assets/archive/{row['ls_tag']}.glb":
                raise ValueError("Indirect Iron binding " + key)
            if key not in roles:
                continue
            original = roles[key]
            code = original["ls_tag"]
            if (key in seen or row["mesh_path"] != path or
                    any(row[k] != original[k] for k in ("id", "asset_tag", "archive_key", "ls_tag", "mesh_path"))
                    or manifest["references"].get(code, {}).get("provider_id") != refs[code]["provider_id"]):
                raise ValueError("Duplicate or changed Iron binding " + key)
            seen.add(key)
    if missing := roles.keys() - seen:
        raise ValueError("Missing Iron binding " + min(missing))
    return roles


def bound_models(source, entries, manifest, public_only=False):
    # Load only the specific north-sector components referenced in this build.
    # Unselected variants of a shared tag (including older pumps) stay untouched.
    public = {code: (asset, label, digest) for code, asset, label, digest in public_models(source)}
    roles = iron_roles(entries, manifest, public, public_only)
    prefixes = ("nukees_cotton_", "nukees_pump_", "comanche_peak_transfer_", "comanche_peak_circuitry_06",
                "nukees_motor_ad_", "nukees_bike_129", "paluxy_lookout_")
    for path, rows in sorted(entries.items()):
        code = Path(path).stem
        if public_only and code not in public:
            continue
        selected = [r for r in rows if r["instance_id"] in roles or r["instance_id"].startswith(prefixes) or
                    (SHARED_SALVAGE.get(r["instance_id"]) == r["ls_tag"] == Path(path).stem
                     and r["ls_tag"] in public) or
                    (r["instance_id"].startswith("nukees_fuel_pump_row_")
                     and r["ls_tag"] == "LS-5921009A8D")]
        if not selected:
            continue
        if len(rows) != len(selected):
            raise ValueError("Shared model would change another location " + path)
        if not re.fullmatch(r"LS-[0-9A-F]{10}", code) or path != f"res://assets/archive/{code}.glb":
            raise ValueError("Malformed component ID")
        label = manifest["references"][code]["provider_id"]
        asset, expected, digest = public.get(code, (None, label, None))
        if not digest and not label.startswith("roblox:"):
            raise ValueError("Unexpected model " + code)
        yield code, asset if public_only else source / (code + ".glb"), expected, digest


def resolver_project(project):
    """Copy the real resolver's tracked parse-time closure, never another cache."""
    src = ROOT / "src"
    # A literal res://rendering/materials preload resolves through this checked-in symlink.
    roots = [src / name for name in (
        "world", "gameplay", "ui", "story", "weather", "core", "actors",
        "first_watch", "beta", "rendering", "vehicles", "afterstorm", "interiors",
        "addons/sky_3d", "addons/dialogue_manager", "addons/phantom_camera",
        "addons/limbo_console",
    )] + [ROOT / "assets/materials/roundhouse"]
    exact = {src / "private_preview/owner_derived_yard.gd",
             src / "content_path.gd", src / "runtime_loader.gd"}
    raw = subprocess.check_output(["git", "-C", str(ROOT), "ls-files", "-s", "-z"])
    tracked_blobs = {}
    for entry in raw.split(b"\0"):
        if not entry:
            continue
        metadata, path = entry.split(b"\t", 1)
        mode, digest, stage = metadata.decode("ascii").split()
        if stage != "0":
            raise ValueError("Unmerged resolver source " + os.fsdecode(path))
        tracked_blobs[Path(os.fsdecode(path))] = (mode, digest)
    tracked = set(tracked_blobs)
    small_suffixes = {".res", ".tres", ".material", ".png", ".tscn", ".gdshader"}

    def small_public_resource(relative, resolved, source):
        excluded = {"tests", "archive", "raw", "private_preview", ".godot", "cache", "caches"}
        return (relative.suffix in small_suffixes
                and not any(part.lower() in excluded or part.lower().startswith(("owner_", "owner-", "private_", "private-"))
                            for part in relative.parts)
                and Path("src") / relative in tracked
                and resolved.is_relative_to(src)
                and not source.is_symlink())

    def allowed(rel):
        relative = Path(rel)
        source = src / relative
        resolved = source.resolve()
        # The public checkout contains optional provider scripts. Their code may be
        # required to parse another class, but their manifests/assets are never copied.
        public_helper = (relative.suffix == ".gd" and relative.parts[:1] == ("private_preview",)
                         and Path("src") / relative in tracked
                         and resolved.is_relative_to(src / "private_preview")
                         and not source.is_symlink())
        # Complete the real source-only dependency closure across the checked-in
        # game. This does not admit tests, caches, raw archives, manifests or
        # other private-preview resources.
        public_code = (relative.suffix in {".gd", ".gdshader", ".gdshaderinc"}
                       and relative.parts[:1] not in {("tests",), ("private_preview",),
                                                       ("archive",), (".godot",)}
                       and Path("src") / relative in tracked
                       and resolved.is_relative_to(src)
                       and not source.is_symlink())
        # Literal public runtime resources stay bounded and exact. No raw
        # archive, owner/private resource, executable or untracked input.
        public_resource = small_public_resource(relative, resolved, source)
        return (not relative.is_absolute() and ".." not in relative.parts
                and resolved.is_relative_to(ROOT)
                and (public_code or public_helper or public_resource or resolved in exact
                     or any(resolved.is_relative_to(folder) for folder in roots))
                and (Path("src") / relative in tracked or resolved.relative_to(ROOT) in tracked)
                and source.is_file())

    # Class-name references in typed variables, static calls and inheritance
    # are parse-time dependencies even when no literal preload names them.
    classes = {}
    for path in sorted(tracked):
        if path.suffix != ".gd" or not path.is_relative_to("src"):
            continue
        rel = path.relative_to("src").as_posix()
        if not allowed(rel):
            continue
        match = re.search(r"(?m)^class_name\s+([A-Za-z_]\w*)\b", (src / rel).read_text(encoding="utf-8"))
        if match:
            name = match.group(1)
            if name in classes and classes[name] != rel:
                raise ValueError("Duplicate resolver class " + name)
            classes[name] = rel

    # Preserve actual autoloads only if a referenced identifier requires them.
    # The isolated checker does not enable the main scene or any owner flags.
    autoloads = {}
    section = False
    for line in (src / "project.godot").read_text(encoding="utf-8").splitlines():
        if line.startswith("["):
            section = line == "[autoload]"
        elif section:
            match = re.fullmatch(r'([A-Za-z_]\w*)="(\*?)res://([^"]+)"', line.strip())
            if match:
                name, enabled, path = match.groups()
                if name in autoloads or name in classes:
                    raise ValueError("Duplicate resolver autoload " + name)
                autoloads[name] = (enabled, path)

    pending = ["world/asset_tag_resolver.gd", "gameplay/visuals.gd", "gameplay/picture.gd"]
    pending.extend(f"addons/sky_3d/src/{name}.gd" for name in
                   ("Sky3D", "SkyDome", "OrbitalElements", "ScatterLib", "TOD_Math", "TimeOfDay"))
    visited = set()
    required_autoloads = set()
    additional_resource_bytes = 0
    origins = {rel: "<resolver roots>" for rel in pending}

    def enqueue(rel, origin):
        origins.setdefault(rel, origin)
        pending.append(rel)

    def dependency_chain(rel):
        chain = [rel]
        while chain[-1] in origins and origins[chain[-1]] not in chain:
            chain.append(origins[chain[-1]])
        return " <- ".join(chain)

    # Strings and comments are not class references. Literal preloads and
    # extends are separately collected from source below.
    noncode = re.compile(r'\"\"\"[\s\S]*?\"\"\"|\'\'\'[\s\S]*?\'\'\'|"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'|#[^\n]*')
    literal = re.compile(r'(?:\bpreload\s*\(\s*|\bextends\s+)"([^"\n]+)"')
    while pending:
        rel = pending.pop()
        if rel in visited:
            continue
        if not allowed(rel):
            raise ValueError("Unexpected resolver dependency " + dependency_chain(rel))
        source = src / rel
        resolved = source.resolve()
        key = (Path("src") / rel if Path("src") / rel in tracked and not source.is_symlink()
               else resolved.relative_to(ROOT))
        if small_public_resource(Path(rel), resolved, source) and not any(
                resolved.is_relative_to(folder) for folder in roots):
            size = source.stat().st_size
            additional_resource_bytes += size
            if size > 5 * 1024 * 1024 or additional_resource_bytes > 25 * 1024 * 1024:
                raise ValueError("Resolver resource budget " + dependency_chain(rel))
        data = source.read_bytes()
        digest = hashlib.sha1(("blob %d\0" % len(data)).encode() + data).hexdigest()
        if key not in tracked_blobs or digest != tracked_blobs[key][1]:
            raise ValueError("Changed resolver source " + dependency_chain(rel))
        visited.add(rel)
        target = project / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target)
        if source.suffix != ".gd":
            # Follow real embedded ext_resource paths in tracked scenes or
            # Godot resources. Any excluded dependency still fails closed.
            if source.suffix in {".res", ".tres", ".material", ".tscn"}:
                for match in re.findall(rb"res://[A-Za-z0-9_./@-]+\.[A-Za-z0-9_]+", data):
                    enqueue(match[6:].decode("ascii"), rel)
            continue
        script = source.read_text(encoding="utf-8")
        if rel.startswith("addons/road-generator/"):
            for icon in re.findall(r'@icon\s*\(\s*"res://([^"]+)"', script):
                enqueue(icon, rel)
        for dependency in literal.findall(script):
            if dependency.startswith("res://"):
                enqueue(dependency[6:], rel)
            elif "://" not in dependency:
                enqueue(posixpath.normpath(posixpath.join(posixpath.dirname(rel), dependency)), rel)
            else:
                raise ValueError("Unexpected resolver resource " + dependency)
        identifiers = set(re.findall(r"\b[A-Za-z_]\w*\b", noncode.sub(" ", script)))
        for name in sorted(identifiers & classes.keys()):
            enqueue(classes[name], rel)
        for name in sorted(identifiers & autoloads.keys()):
            required_autoloads.add(name)
            enqueue(autoloads[name][1], rel)

    shutil.copyfile(ROOT / "tools/check_world_model.gd", project / "check_world_model.gd")
    config = "config_version=5\n"
    if required_autoloads:
        config += "\n[autoload]\n"
        for name in sorted(required_autoloads):
            enabled, rel = autoloads[name]
            config += f'{name}="{enabled}res://{rel}"\n'
    (project / "project.godot").write_text(config, encoding="utf-8")


def check_batch(project, groups, manifest):
    # One isolated import for the batch. Run the original native checker on
    # each candidate with all competing bindings visible to lookup().
    resolver_project(project)
    world_intake.run_godot("godot", project, "--import")
    for path, rows in groups.items():
        payload = dict(manifest=manifest, items=rows, path=path)
        (project / "input.json").write_text(json.dumps(payload))
        output = world_intake.run_godot("godot", project, "--quit-after", "2", "-s", "res://check_world_model.gd")
        if f"PASS resolver {path} placements {len(rows)}" not in output.splitlines():
            raise ValueError("Unresolved " + path + "\n" + output)
        print(output.strip())


def stage(dest, source, bound=False):
    dest = dest.resolve()
    if (any((d / ".git").exists() for d in (dest, *dest.parents)) or dest == ROOT
            or not (dest / "src/project.godot").is_file()):
        raise ValueError("Use an isolated copy of the game")
    manifest = load(dest / "content/assets/archive_manifest.json")
    entries = {}
    for zone in load(dest / "content/zones/sector_index.json")["sectors"]:
        for row in load(dest / "content/zones" / (zone["id"] + ".json"))["objects"]:
            entries.setdefault(row["mesh_path"], []).append(row)
    models = list(bound_models(source, entries, manifest, public_only=not bound))
    if not bound and len(models) != len(checksums("models")):
        raise ValueError("Incomplete public Iron binding set")
    target = dest / "src/assets/archive"
    if not target.resolve().is_relative_to(dest):
        raise ValueError("Archive path leaves the export")
    target.mkdir(exist_ok=True, parents=True)
    with tempfile.TemporaryDirectory(dir=dest) as cache:
        pending = []
        groups = {}
        archive = Path(cache) / "assets/archive"
        archive.mkdir(parents=True)
        for code, asset, label, digest in models:
            name = asset.stem
            path = "res://assets/archive/" + code + ".glb"
            rows = entries.get(path, [])
            if not rows or any(manifest["references"][r["ls_tag"]]["provider_id"] != label for r in rows):
                raise ValueError("Wrong slot for " + name)
            ref = manifest["references"][code]
            if ref["provider_id"] != label:
                raise ValueError("Unexpected reference for " + name)
            data = asset.read_bytes()
            if digest and hashlib.sha256(data).hexdigest() != digest:
                raise ValueError("Unexpected bytes for " + name)
            file = target / (code + ".glb")
            if file.is_symlink() or (file.exists() and file.read_bytes() != data):
                raise ValueError("Occupied " + str(file))
            print("Checking", name, flush=True)
            world_intake.inspect_glb(data)
            staged = archive / file.name
            staged.write_bytes(data)
            pending.append((staged, file))
            groups[path] = rows
        check_batch(Path(cache), groups, manifest)
        for staged, file in pending:
            if not file.exists():
                staged.replace(file)
    print("Validated", len(models), "source models")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("export", type=Path)
    parser.add_argument("models", type=Path)
    parser.add_argument("--bound", action="store_true",
                        help="Use supplied, preflighted LS-*.glb components from a local directory")
    args = parser.parse_args()
    stage(args.export, args.models, args.bound)
