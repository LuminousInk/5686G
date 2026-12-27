#!/usr/bin/env python3
"""Acquire only exact author-licensed virtual display assets, no game integration."""
import hashlib,pathlib,urllib.request,struct,sys
REF="763173ed036ebbee32c2a7bf6aefa19748df89ff"
ROOT=pathlib.Path(sys.argv[1])
BASE=f"https://raw.githubusercontent.com/ufoaiorg/ufoai/{REF}/base/models/weapons/plasrifle/"
PINS={
 "plasrifle.md2":(4640,"1321c122475b9064bce9a918151df1d0d5596e58","29d0bfabfacdef38ea8253cd178f0c50b18117323c10c689ec53eb15804c1c08"),
 "plasrifle.jpg":(26687,"ee899788b7a5a0057dd58c355fbd0270e1ee7c57","82c75f897329d476e5e3972d13182fc4652d80c381d59b190aff3b5aeb3e57f6"),
 "plasrifle_gm.png":(439,"2ad1d4354de95013a2357f57e162f376c41b060f","4769290d5caa4c31df8b33a77ac42390b74d78d20aafda189d342be4d59b0dd0"),
 "plasrifle.tag":(144,"c97755ef80782fc8dd8c8ab2112a25303762381a","7a7c95be782ab1afc30567cbc7db94983d5557de15ca0dd5871833f0924e9471"),
}
def blob(b):return hashlib.sha1(b"blob "+str(len(b)).encode()+b"\0"+b).hexdigest()
assert not ROOT.exists(),"use untouched private root"
checked={}
for name,(size,git,sha) in PINS.items():
 with urllib.request.urlopen(BASE+name,timeout=20) as r: b=r.read(size+1)
 assert len(b)==size and blob(b)==git and hashlib.sha256(b).hexdigest()==sha,name
 checked[name]=b
h=struct.unpack_from("<17i",checked["plasrifle.md2"])
assert h[0]==844121161 and h[1]==8 and h[-1]==len(checked["plasrifle.md2"]) and (h[8],h[10])==(248,1)
ROOT.mkdir(parents=True,exist_ok=False)
for name,b in checked.items():
 with (ROOT/name).open("xb") as out:out.write(b)
 print(name,len(b),blob(b),hashlib.sha256(b).hexdigest())
print("VIRTUAL_PROP_PRIVATE_SOURCE_PASS triangles=248 source_frames=1; GPL distribution HOLD; native untested")
