"""Validate every content file, rejecting unknown categories and duplicate keys."""
import json
from pathlib import Path

from jsonschema import Draft202012Validator

ROOT = Path(__file__).resolve().parents[1]


def unique(pairs):
    result = dict(pairs)
    if len(result) != len(pairs):
        raise ValueError("Duplicate JSON key")
    return result


def read(path):
    return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique)


schema = read(ROOT / "tools/schemas/zone.json")
Draft202012Validator.check_schema(schema)
validators = {"zones": Draft202012Validator(schema)}
content = ROOT / "content"
files = sorted(content.rglob("*.json"))
if content / "zones/roundhouse_greybox.json" not in files:
    raise SystemExit("Missing Roundhouse")
for path in files:
    relative = path.relative_to(content)
    # File-specific opt-in schemas allow each content lane to validate independently.
    # Roundhouse always retains the original schema and capsule check.
    specific_schema = ROOT / "tools/schemas/content" / relative
    roundhouse = relative.parent == Path("zones") and relative.name.startswith("roundhouse")
    if specific_schema.is_file() and not roundhouse:
        local_schema = read(specific_schema)
        Draft202012Validator.check_schema(local_schema)
        validator = Draft202012Validator(local_schema)
    else:
        validator = validators.get(str(relative.parent))
    if validator is None:
        raise SystemExit(f"No schema for {relative}")
    zone = read(path)
    validator.validate(zone)
    if relative.parent == Path("zones") and zone["ticket"]["height"] < 2 * zone["ticket"]["radius"]:
        raise SystemExit(f"{relative}: capsule shorter than diameter")
    print(f"PASS {relative}")
