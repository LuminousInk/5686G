#!/usr/bin/env python3
"""Poly Haven shortlist and explicit verified CC0-only downloads."""
import argparse, hashlib, json, os, re, sys, tempfile, urllib.parse, urllib.request
from pathlib import Path
API = "https://api.polyhaven.com"
LICENSE = "https://polyhaven.com/license"
TERMS = "https://polyhaven.com/our-api"
HOSTS = {"api.polyhaven.com", "dl.polyhaven.org", "cdn.polyhaven.com"}
RULES = {
    "cracked-oil-concrete": (1, (r"concrete", r"crack", r"oil|stain|greas")),
    "weathered-red-brick": (1, (r"brick", r"red|terracotta", r"weather|worn|aged|old")),
    "rusted-corrugated-iron": (1, (r"metal|iron|steel", r"corrugat|ribbed", r"rust|corrod")),
    "cast-iron": (1, (r"cast.?iron",)),
    "desert-caliche": (1, (r"desert|arid|dry", r"caliche|limestone|chalk|calcareous")),
    "golden-hour-desert": (0, (r"desert|arid", r"golden.hour|sunset|sunrise|dusk|dawn")),
}
def checked_url(url):
    p = urllib.parse.urlsplit(url)
    if p.scheme != "https" or p.hostname not in HOSTS or p.username or p.password or p.port not in (None,443):
        raise ValueError("untrusted provider URL")
    return url
class SafeRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return super().redirect_request(req, fp, code, msg, headers, checked_url(newurl))
def opener(ua):
    o = urllib.request.build_opener(SafeRedirect())
    return lambda url: o.open(urllib.request.Request(checked_url(url), headers={"User-Agent": ua}), timeout=30)
def get_json(open_url, url):
    with open_url(url) as r:
        data = r.read(32*1024*1024+1)
    if len(data) > 32*1024*1024: raise ValueError("API response too large")
    value = json.loads(data)
    if not isinstance(value, dict): raise ValueError("expected API object")
    return value
def shortlist(assets):
    result = {k: [] for k in RULES}
    for key, meta in sorted(assets.items()):
        if not re.fullmatch(r"[a-zA-Z0-9_-]+",key) or not isinstance(meta,dict): continue
        if "license" in meta and str(meta["license"]).lower() not in {"cc0","cc0-1.0","https://creativecommons.org/publicdomain/zero/1.0/"}: continue
        info = key+" "+json.dumps({k:meta.get(k) for k in ("name","description","category","categories","tags","attributes")})
        for category,(typ, patterns) in RULES.items():
            if meta.get("type")==typ and all(re.search(p,info,re.I) for p in patterns):
                result[category].append({"id":key,"name":meta.get("name"),"type":typ,"license":"CC0-1.0","license_url":LICENSE,"source_url":"https://polyhaven.com/a/"+key,"authors":meta.get("authors",{}),"metadata":meta})
    return result
def plan_maps(files, typ, maxres):
    # Provider keys map_type -> resolution -> format -> metadata.
    roles = {"hdri":("hdr",)} if typ==0 else {"Diffuse":("png","jpg"),"nor_gl":("png",),"Rough":("png","jpg"),"Displacement":("png",),"Metal":("png","jpg"),"AO":("png","jpg")}
    found={}
    for role, formats in roles.items():
        lookup={k.casefold():v for k,v in files.items()}
        node=lookup.get(role.casefold(),{})
        aliases={"Diffuse":("diff","albedo"),"Rough":("roughness",),"Displacement":("disp",),"Metal":("metallic",)}
        if not node:
            node=next((lookup[k] for k in aliases.get(role,()) if k in lookup),{})
        for res in ([maxres,"1k"] if maxres=="2k" else ["1k"]):
            for fmt in formats:
                m=node.get(res,{}).get(fmt)
                if isinstance(m,dict):
                    checked_url(m["url"])
                    if not isinstance(m.get("size"),int) or not 0<m["size"]<=64*1024*1024 or not re.fullmatch("[a-fA-F0-9]{32}",m.get("md5","")): raise ValueError("missing/unsafe size or MD5")
                    found[role]=dict(m,resolution=res,format=fmt)
                    break
            if role in found: break
    required={"hdri"} if typ==0 else {"Diffuse","nor_gl","Rough"}
    if not required<=found.keys(): raise ValueError("required maps unavailable <= requested resolution")
    return found
def dimensions(path, fmt):
    with path.open("rb") as f:
        if fmt=="hdr":
            b=f.read(8192)
            if not b.startswith((b"#?RADIANCE",b"#?RGBE")): raise ValueError("not Radiance HDR")
            m=re.search(rb"(?m)^[+-]Y ([0-9]+) [+-]X ([0-9]+)\r?$",b)
            if not m: raise ValueError("HDR dimensions unavailable")
            return int(m[2]),int(m[1])
        if fmt=="png":
            b=f.read(24)
            if b[:8]!=b"\x89PNG\r\n\x1a\n" or b[12:16]!=b"IHDR": raise ValueError("not PNG")
            return int.from_bytes(b[16:20],"big"),int.from_bytes(b[20:24],"big")
        # Pillow optional for JPEG; if unavailable fail closed (never guess).
        from PIL import Image
        with Image.open(path) as im:
            if im.format!="JPEG": raise ValueError("not JPEG")
            return im.size
def safe_cache(cache):
    cache=cache.absolute()
    if cache.name!=".polyhaven-cache": raise ValueError("cache must be named .polyhaven-cache")
    for p in [cache,*cache.parents]:
        if p.is_symlink(): raise ValueError("symlinked cache forbidden")
    cache.mkdir(parents=True, exist_ok=True)
    marker=cache/".gitignore"
    if marker.is_symlink(): raise ValueError("symlinked ignore forbidden")
    if not marker.exists(): marker.write_text("*\n")
    elif marker.read_text()!="*\n": raise ValueError("cache .gitignore must be '*'")
    return cache
def verify_file(path,m):
    sha=hashlib.sha256(); md5=hashlib.md5(usedforsecurity=False); n=0
    with path.open("rb") as f:
        for b in iter(lambda:f.read(1024*1024),b""):
            n+=len(b)
            if n>m["size"]: raise ValueError("size exceeded")
            sha.update(b);md5.update(b)
    if n!=m["size"] or md5.hexdigest()!=m["md5"].lower(): raise ValueError("size/hash mismatch")
    dims=dimensions(path,m["format"])
    limit=int(m["resolution"][0])*1024
    if not all(0<d<=limit for d in dims): raise ValueError("actual dimensions exceeded selected resolution")
    return {"sha256":sha.hexdigest(),"dimensions":dims,"bytes":n}
def download(open_url, cache, asset, role, m, budget):
    path=cache/f"{asset}_{role}_{m['resolution']}.{m['format']}"
    if path.is_symlink(): raise ValueError("symlink path forbidden")
    if path.exists():
        return dict(m,local_path=path.name,**verify_file(path,m))
    if m["size"]>budget: raise ValueError("download budget exceeded")
    tmp=None
    try:
        with tempfile.NamedTemporaryFile(dir=cache,prefix=".part-",delete=False) as f:
            tmp=Path(f.name)
            n=0
            with open_url(m["url"]) as r:
                for b in iter(lambda:r.read(1024*1024),b""):
                    n+=len(b)
                    if n>m["size"]: raise ValueError("response size exceeded")
                    f.write(b)
        summary=verify_file(tmp,m)
        # Atomic exclusive publication, no overwrite on races.
        os.link(tmp,path)
        return dict(m,local_path=path.name,**summary)
    finally:
        if tmp: tmp.unlink(missing_ok=True)
def main(argv=None):
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--repo",required=True,help="real repo URL or project contact")
    p.add_argument("--resolution",choices=["1k","2k"],default="1k")
    p.add_argument("--cache",type=Path,default=Path(".polyhaven-cache"))
    p.add_argument("--download",action="append",default=[],metavar="ASSET",help="explicit shortlisted asset ID")
    p.add_argument("--budget-mib",type=int,default=64)
    a=p.parse_args(argv)
    try:
        if not re.fullmatch(r"[!-~]{1,200}",a.repo) or any(x in a.repo for x in ("(",")",";","<",">")): raise ValueError("invalid repository identity")
        if a.budget_mib<1 or a.budget_mib>256 or len(set(a.download))>6: raise ValueError("bounded budget / six selected assets maximum")
        ua=f"FalloutLoneStarPipeline/1.0 ({a.repo}; texture-fetcher)"
        fetch=opener(ua); candidates=shortlist(get_json(fetch,API+"/assets"))
        out={"schema_version":1,"provider":"Poly Haven","license_url":LICENSE,"api_terms":TERMS,"shortlist":candidates,"downloads":{},"unmatched":[k for k,v in candidates.items() if not v]}
        known={m["id"]:m for group in candidates.values() for m in group}
        if not set(a.download)<=known.keys(): raise ValueError("asset not shortlisted; no substitution")
        if a.download:
            plans={asset:plan_maps(get_json(fetch,API+"/files/"+asset),known[asset]["type"],a.resolution) for asset in sorted(set(a.download))}
            budget=a.budget_mib*1024*1024
            if sum(m["size"] for maps in plans.values() for m in maps.values())>budget: raise ValueError("planned bytes exceed budget")
            cache=safe_cache(a.cache)
            for asset,maps in plans.items():
                out["downloads"][asset]={role:download(fetch,cache,asset,role,m,budget) for role,m in maps.items()}
        print(json.dumps(out,indent=2,sort_keys=True))
        return 0
    except (OSError,ValueError,KeyError,TypeError,AttributeError,ImportError) as e:
        print(f"polyhaven HOLD: {e}",file=sys.stderr);return 1
if __name__=="__main__": sys.exit(main())
