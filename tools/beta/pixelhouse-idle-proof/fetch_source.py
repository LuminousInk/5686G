import hashlib,io,pathlib,sys,urllib.request,zipfile
dest=pathlib.Path(sys.argv[1]);dest.mkdir(parents=True,exist_ok=False)
u="https://opengameart.org/sites/default/files/zombie.zip"
pins={"fury.FBX":"aa105d2165e3586ac995e48bceda9159a7f092b8c0a18352ceae0e2596be5076","walk.FBX":"b5a2f11c36432ec88a8aebf5e33cd79fe470d42e5f7ca98d6801bdec3a2c4bd9","dead.FBX":"bdd27d11c1c0e9b5fe799c4f13e86efc216f29c5ed6dde38b838814865888d9a","normal.JPG":"0a26fe64bc1295909fdf3ca1932defd011742a31eb0c1fdd72ff7c3f372986dd","difusse.jpg":"1f95f5f06ec5c2b7bf0c8225217c59b0b5900d690b6ed8144ef54a1cebab78ff","especular.jpg":"344ef88b19a0c2178cc0bb42ad27e360b0c893c2bf341611ac43b52d3fcf350b","read first.txt":"68dcbcbfebcc7a465c7eb545a46e321642eb629e5bc9627122c75a8e8dc36dd3"}
H=lambda b:hashlib.sha256(b).hexdigest()
with urllib.request.urlopen(urllib.request.Request(u,headers={"User-Agent":"LoneStar source diagnostic"}),timeout=40) as f:b=f.read(6_000_001)
assert len(b)==5060592 and H(b)=="062733d16d1ac3146fd82de55ffadb71ab09fcad119c2f8002edae50b9d2a880"
(dest.parent/"zombie.zip").write_bytes(b)
a=dest/"assets";a.mkdir()
with zipfile.ZipFile(io.BytesIO(b)) as z:
 assert set(z.namelist())==pins.keys()
 for n,h in pins.items():
  x=z.read(n);assert H(x)==h
  if n.endswith(".FBX"):(a/n.lower()).write_bytes(x)
  elif n in ("difusse.jpg","normal.JPG","especular.jpg"):(a/n).write_bytes(x)
  else:(dest.parent/n).write_bytes(x)
# Exact original author file role aliases only; FBX historical filenames differ.
for n in ("difuso2.jpg","zombie_diffuse3.jpg"):(dest/n).write_bytes((a/"difusse.jpg").read_bytes())
(dest/"mapas_normals.JPG").write_bytes((a/"normal.JPG").read_bytes())
