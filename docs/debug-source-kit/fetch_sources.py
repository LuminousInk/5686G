"""Acquire only exact public CC0 source files listed in the checked-in manifest."""
import concurrent.futures
import hashlib
import json
import pathlib
import re
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent
SOURCE = json.loads((ROOT / "source-download-manifest.json").read_text())

def fetch(base, name, meta):
    rel = pathlib.PurePosixPath(name)
    if rel.is_absolute() or ".." in rel.parts or len(rel.parts) > 2:
        raise ValueError("Untrusted relative source path")
    url = urllib.parse.urlsplit(meta["url"])
    if url.scheme != "https" or url.netloc != "dl.polyhaven.org" or not 0 < meta["size"] <= 25_000_000:
        raise ValueError("Source is not an allowed publisher file")
    path = base.joinpath(*rel.parts)
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.is_file():
        blob = path.read_bytes()
        if len(blob) == meta["size"] and hashlib.md5(blob).hexdigest() == meta["md5"]:
            return receipt(name, meta, blob)
    request = urllib.request.Request(meta["url"], headers={"User-Agent":"LoneStarSourceIntake/1.0 (licensed model debug review)"})
    with urllib.request.urlopen(request, timeout=25) as response:
        if urllib.parse.urlsplit(response.geturl()).netloc != "dl.polyhaven.org":
            raise ValueError("Unexpected publisher redirect")
        blob = response.read(meta["size"] + 1)
    if len(blob) != meta["size"] or hashlib.md5(blob).hexdigest() != meta["md5"]:
        raise ValueError("Publisher size/hash mismatch")
    path.write_bytes(blob)
    return receipt(name, meta, blob)

def receipt(name, meta, blob):
    return {"path":name, "bytes":len(blob), "source_url":meta["url"], "md5":meta["md5"], "sha256":hashlib.sha256(blob).hexdigest()}

def load_source(row):
    ident, provider = row["id"], row["provider_id"]
    if not re.fullmatch(r"[A-Za-z0-9_\-]+", ident) or not re.fullmatch(r"[A-Za-z0-9_]+", provider):
        return None, {"id":ident, "status":"Invalid source identity"}
    base = ROOT / "assets" / ident
    root = provider + "_1k.gltf"
    manifest = row["gltf_1k"]
    expected = {root:{k:manifest[k] for k in ("url","md5","size")}, **manifest["include"]}
    try:
        if sum(f["size"] for f in expected.values()) > 35_000_000:
            raise ValueError("Per-model byte budget exceeded")
        files = [fetch(base, name, data) for name,data in expected.items()]
        doc = json.loads((base / root).read_bytes())
        refs = {x["uri"] for key in ("buffers","images") for x in doc.get(key,[]) if "uri" in x}
        if refs != set(expected)-{root}:
            raise ValueError("Source relative URI closure mismatch")
        if any(ext not in ("KHR_materials_specular","KHR_texture_transform","KHR_materials_ior") for ext in doc.get("extensionsRequired", [])):
            raise ValueError("Unsupported required source extension")
        asset = {k:row[k] for k in ("id","name","visual_grade","source_url","license")}
        asset.update(asset_path="res://assets/"+ident+"/"+root, sha256=files[0]["sha256"], dependencies=files,
                     provenance="Independent CC0 source", bytes=sum(f["bytes"] for f in files))
        print(f"VERIFIED {ident}: {len(files)} files", flush=True)
        return asset,None
    except Exception as error:
        print(f"HOLD {ident}: {error}", flush=True)
        return None,{"id":ident,"name":row["name"],"status":str(error)}

def main():
    with concurrent.futures.ThreadPoolExecutor(max_workers=5) as pool:
        results = list(pool.map(load_source, SOURCE["assets"]))
    ready = [asset for asset, _ in results if asset]
    held = SOURCE["hold"] + [error for _,error in results if error]
    (ROOT/"manifest.json").write_text(json.dumps({"scope":SOURCE["scope"],"assets":ready,"hold":held},indent=2)+"\n")
    print(f"READY {len(ready)}/{len(SOURCE['assets'])} publisher packages")
    return 0 if len(ready)==len(SOURCE["assets"]) else 1

if __name__ == "__main__":
    raise SystemExit(main())
