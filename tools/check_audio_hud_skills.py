"""Source-only manifest/docs checks; not a runtime integration or media test."""
import copy
import json
from pathlib import Path
import re
from jsonschema import Draft202012Validator

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = "content/audio/sfx_manifest.json"
SCHEMA = "tools/schemas/content/audio/sfx_manifest.json"
SKILLS = ("character-rig", "game-vfx", "aaa-realism-persistence", "video-to-animations")
EXPECTED = ["footstep.concrete","footstep.caliche","footstep.metal","combat.gunshot","combat.enemy_shot","combat.reload","combat.hit_confirm","combat.turret_spinup","trade.cap","build.snap","locomotive.no6.steam_hiss"]
REQUIRED = (MANIFEST, SCHEMA, "docs/ui/hud_layout_spec.md", "docs/ui/audio_hud_skills_README.md",
            *(f"skills/{n}/SKILL.md" for n in SKILLS))

def unique(pairs):
    result = dict(pairs)
    if len(result) != len(pairs):
        raise ValueError("Duplicate JSON key")
    return result

def load(s):
    return json.loads(s, object_pairs_hook=unique)

def check(files):
    assert all(p in files for p in REQUIRED), "missing lane file"
    schema = load(files[SCHEMA])
    Draft202012Validator.check_schema(schema)
    validator = Draft202012Validator(schema)
    manifest = load(files[MANIFEST])
    validator.validate(manifest)
    assert len(manifest["assets"]) == len(EXPECTED)
    assert {x["id"] for x in manifest["assets"]} == set(EXPECTED)
    hud = files["docs/ui/hud_layout_spec.md"]
    for term in ("design specification only", "Compass", "Build mode", "Trade", "G-key", "44×44", "Astra", "320×844"):
        assert term in hud, term
    for name in SKILLS:
        t = files[f"skills/{name}/SKILL.md"]
        assert re.match(fr"^---\nname: {re.escape(name)}\ndescription: [^\n]+\n---\n", t), name
        assert "## Workflow" in t and "## Acceptance" in t and "Godot 4.6" in t
        assert "MengTo/Skills" in t and "LICENSE" in t
    # Fail-closed negative controls; neither changes any source file.
    missing = copy.deepcopy(manifest); missing["assets"].pop()
    duplicate = copy.deepcopy(manifest); duplicate["assets"][0] = duplicate["assets"][1]
    injected = copy.deepcopy(manifest); injected["assets"][0]["asset"]["local_path"] = "unverified.wav"
    music = copy.deepcopy(manifest); music["music"]["assets"] = ["unverified.ogg"]
    extra = copy.deepcopy(manifest); extra["assets"][0]["unknown"] = True
    wrong_bus = copy.deepcopy(manifest); wrong_bus["assets"][0]["bus"] = "UI"
    bad_pitch = copy.deepcopy(manifest); bad_pitch["assets"][0]["pitch_scale"] = [1.15, 0.9]
    loop = copy.deepcopy(manifest); loop["assets"][0]["playback"] = "loop_optional"
    for bad in (missing, duplicate, injected, music, extra, wrong_bus, bad_pitch, loop):
        assert not validator.is_valid(bad), "unsafe manifest accepted"
    try:
        load('{"asset":null,"asset":"unverified"}')
    except ValueError:
        pass
    else:
        raise AssertionError("duplicate JSON keys accepted")
    return "PASS audio/HUD/skills source-only: 11 slots, strict schema, 4 skills, HUD modes, 9 negative checks; no runtime/audio test"

if __name__ == "__main__":
    files = {}
    for name in REQUIRED:
        path = ROOT / name
        if path.is_symlink():
            raise AssertionError(f"unexpected symlink: {name}")
        files[name] = path.read_text(encoding="utf-8")
    print(check(files))
