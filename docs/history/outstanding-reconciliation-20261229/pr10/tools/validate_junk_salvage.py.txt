"""Validate the draft junk salvage catalog; no runtime integration implied."""
import copy
import json
from pathlib import Path
from jsonschema import Draft202012Validator

ROOT = Path(__file__).resolve().parents[1]

def read(path):
    def unique(pairs):
        out = dict(pairs)
        if len(out) != len(pairs):
            raise ValueError("duplicate JSON key")
        return out
    return json.loads(path.read_text(), object_pairs_hook=unique)

def validate(doc, schema):
    Draft202012Validator.check_schema(schema)
    Draft202012Validator(schema).validate(doc)
    components = set(doc["component_ids"])
    ids = set()
    for row in doc["junk"]:
        if row["id"] in ids or row["id"] in components:
            raise ValueError("duplicate or conflicting junk ID")
        ids.add(row["id"])
        seen = set()
        for part in row["components"]:
            cid = part["component_id"]
            if cid not in components or cid in seen:
                raise ValueError("unknown or duplicate component reference")
            seen.add(cid)
    return len(ids), len(components)

def main():
    from jsonschema.exceptions import ValidationError
    data = read(ROOT / "content/items/junk_salvage.json")
    schema = read(ROOT / "tools/schemas/content/items/junk_salvage.json")
    n, c = validate(data, schema)
    tests = {
        "duplicate item": lambda d: d["junk"].append(copy.deepcopy(d["junk"][0])),
        "unknown component": lambda d: d["junk"][0]["components"][0].update(component_id="nonexistent"),
        "duplicate component": lambda d: d["junk"][0]["components"].append(copy.deepcopy(d["junk"][0]["components"][0])),
        "zero quantity": lambda d: d["junk"][0]["components"][0].update(quantity=0),
        "fractional quantity": lambda d: d["junk"][0]["components"][0].update(quantity=1.5),
        "empty breakdown": lambda d: d["junk"][0].update(components=[]),
        "unknown property": lambda d: d["junk"][0].update(extra=True),
        "component collision": lambda d: d["junk"][0].update(id=d["component_ids"][0]),
        "duplicate component ID": lambda d: d["component_ids"].append(d["component_ids"][0]),
        "bad stack": lambda d: d["junk"][0].update(max_stack=0),
    }
    for name, mutate in tests.items():
        candidate = copy.deepcopy(data)
        mutate(candidate)
        try:
            validate(candidate, schema)
        except (ValueError, ValidationError):
            continue
        raise AssertionError(f"invalid fixture accepted: {name}")
    print(f"PASS {n} junk rows, {c} components; 1 valid + {len(tests)} negative cases")

if __name__ == "__main__":
    main()
