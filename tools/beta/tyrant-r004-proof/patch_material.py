#!/usr/bin/env python3
"""R004 private append-only material variant; NEVER modifies accepted R001 GLB.
No network. Input authorized source map files must match git blob+size+fresh root-provided SHA256.
No source geometry/skin/frame/UV/diffuse changes. Exact shader role, not original renderer parity."""
import argparse,hashlib,io,json,pathlib,struct
import numpy as np
from PIL import Image
GLB_PIN="d45c4a43d6d9029f2bc622a58735483b204eb69b766f3d291c140d0ac7775831"
IQE_PIN="381ab456bdf931a40fed2cef33a4492c7006d45a2b4010d073cd92d4aa14855e"
DEPS={"level4b_n.png":(11751684,"4dc08d334d943cd4d76aab16013dfeccd96f1325"),
"level4h_n.png":(10969378,"c8389d6869cacf6495eb613f3cd847567ad0c6a1"),
"level4h_a.png":(18567,"001adc2b3856bc244e063f7b3f33acdfd087db6c")}
ROOT_SHA={"level4b_n.png":"c0f0680d56917181e282a185ae49f80dbc491f961cf009d1e9598af82930f499","level4h_n.png":"7b7a1a71d0a5f9499308150a981bc1bf287aa8d0dfb4b366b413a6a57f929886","level4h_a.png":"95ecd97267bf8ceea6d35405a2b9ba0735b462f0ef3e1a1a6533101ccc2d16a3"}
C=np.array([[0,1,0],[0,0,1],[1,0,0]],np.float64)
assert np.linalg.det(C)==1
def sha(x):return hashlib.sha256(x).hexdigest()
def gitblob(x):return hashlib.sha1(b"blob "+str(len(x)).encode()+b"\0"+x).hexdigest()
def main():
 p=argparse.ArgumentParser();p.add_argument("base",type=pathlib.Path);p.add_argument("source",type=pathlib.Path);p.add_argument("sha_manifest",type=pathlib.Path);p.add_argument("out",type=pathlib.Path);p.add_argument("witness_json",type=pathlib.Path);a=p.parse_args()
 assert not a.out.exists() and not a.witness_json.exists()
 orig=a.base.read_bytes();assert sha(orig)==GLB_PIN and len(orig)==13221864
 mg,ver,total=struct.unpack_from("<III",orig);assert (mg,ver,total)==(0x46546c67,2,len(orig))
 jlen,jtype=struct.unpack_from("<II",orig,12);assert jtype==0x4e4f534a
 j=json.loads(orig[20:20+jlen]);blen,btype=struct.unpack_from("<II",orig,20+jlen);assert btype==0x004e4942
 basebin=orig[28+jlen:];assert len(basebin)==blen==j["buffers"][0]["byteLength"]
 original_accessor_count=len(j["accessors"]);original_mesh=json.loads(json.dumps(j["meshes"]))
 frozen={k:json.dumps(j[k],sort_keys=True) for k in ["animations","nodes","skins","scenes","accessors","bufferViews","images","textures","samplers"]}
 raw=(a.source/"level4.iqe").read_bytes();assert sha(raw)==IQE_PIN
 records=[]
 for line in raw.decode().splitlines():
  t=line.split()
  if not t:continue
  if t[0]=="animation":break
  if t[0]=="mesh":records.append({k:[] for k in ["vp","vn","vt","vx"]})
  if t[0] in ("vp","vn","vt","vx"):records[-1][t[0]].append([float(x) for x in t[1:]])
 assert len(records)==len(j["meshes"])==2
 pin=json.loads(a.sha_manifest.read_text());assert pin==ROOT_SHA and set(pin)==set(DEPS)
 buf=bytearray(basebin)
 def view(data,target=None):
  while len(buf)%4:buf.append(0)
  ix=len(j["bufferViews"]);d={"buffer":0,"byteOffset":len(buf),"byteLength":len(data)}
  if target:d["target"]=target
  j["bufferViews"].append(d);buf.extend(data);return ix
 def acc(arr):
  arr=np.asarray(arr,"<f4");ix=len(j["accessors"])
  j["accessors"].append({"bufferView":view(arr.tobytes(),34962),"componentType":5126,"type":"VEC4","count":len(arr)});return ix
 def oldarray(ix):
  d=j["accessors"][ix];v=j["bufferViews"][d["bufferView"]];k={"VEC2":2,"VEC3":3,"VEC4":4}[d["type"]];assert d["componentType"]==5126 and "byteStride" not in v
  return np.frombuffer(basebin,"<f4",d["count"]*k,v["byteOffset"]+d.get("byteOffset",0)).reshape(-1,k)
 def pinned(name):
  b=(a.source/name).read_bytes();sz,git=DEPS[name];assert len(b)==sz and gitblob(b)==git and sha(b)==pin[name]
  im=Image.open(io.BytesIO(b));im.load();assert im.width<=8192 and im.height<=8192 and im.mode in ("RGB","RGBA","L","LA","P")
  return b,im
 def derivative(name,normal):
  raw,im=pinned(name);size=im.size
  target=tuple(max(1,round(x*min(1,2048/max(size)))) for x in size)
  if normal and target!=size:
   # Source Daemon normalMap consumes XY, reconstructs positive Z. Average actual
   # vectors in float linear data, then normalize (no color/green flip, no fake detail).
   v=np.asarray(im.convert("RGB"),np.float32)/127.5-1
   v[:,:,2]=np.sqrt(np.maximum(0,1-np.sum(v[:,:,:2]**2,axis=-1)))
   out=np.stack([np.asarray(Image.fromarray(v[:,:,k],mode="F").resize(target,Image.Resampling.LANCZOS)) for k in range(3)],axis=-1)
   length=np.linalg.norm(out,axis=-1,keepdims=True);out/=np.maximum(length,1e-12);out[length[:,:,0]<1e-12]=[0,0,1]
   converted=Image.fromarray(np.rint(np.clip((out+1)*127.5,0,255)).astype("uint8"),"RGB")
   o=io.BytesIO();converted.save(o,format="PNG",optimize=False);data=o.getvalue()
   op="linear tangent-vector LANCZOS downsample + renormalization; original XY channel orientation, positive Z source convention"
  elif target!=size:
   converted=im.convert("RGB").resize(target,Image.Resampling.LANCZOS);o=io.BytesIO();converted.save(o,format="PNG",optimize=False);data=o.getvalue();op="RGB resize only"
  else:
   data=raw;op="exact original bytes, no resize"
  ix=len(j["images"]);j["images"].append({"name":name,"bufferView":view(data),"mimeType":"image/png","extras":{"source_sha256":sha(raw),"source_git_blob":DEPS[name][1],"source_dimensions":list(size),"derived_sha256":sha(data),"derived_dimensions":list(target),"operation":op}})
  ti=len(j["textures"]);j["textures"].append({"source":ix,"sampler":0})
  return ti
 scale=j["asset"]["extras"]["source_to_display_scale"];floor=j["asset"]["extras"]["source_bind_floor_z"]
 witness={}
 for i,r in enumerate(records):
  prim=j["meshes"][i]["primitives"][0];attrs=prim["attributes"];assert "TANGENT" not in attrs
  pos=np.asarray(r["vp"])@C.T*scale+np.array([0,-floor*scale,0])
  normal=np.asarray(r["vn"])@C.T;uv=np.asarray(r["vt"]);T=np.asarray(r["vx"])
  assert np.max(abs(oldarray(attrs["POSITION"])-pos))<2e-7
  assert np.max(abs(oldarray(attrs["NORMAL"])-normal))<1e-7
  assert np.max(abs(oldarray(attrs["TEXCOORD_0"])-uv))<1e-7
  tangent=np.column_stack((T[:,:3]@C.T,T[:,3]))
  assert np.all(np.isin(tangent[:,3],[-1,1])) and np.max(abs(np.sum(normal*tangent[:,:3],1)))<2e-5
  attrs["TANGENT"]=acc(tangent)
  m=j["materials"][i];m["normalTexture"]={"index":derivative(["level4b_n.png","level4h_n.png"][i],True),"scale":1.0}
  witness[j["meshes"][i]["name"]]={"position":pos.tolist(),"normal":normal.tolist(),"uv":uv.tolist(),"tangent":tangent.tolist()}
 head=j["materials"][1];head["alphaMode"]="MASK";head["alphaCutoff"]=128/255
 head["emissiveTexture"]={"index":derivative("level4h_a.png",False)};head["emissiveFactor"]=[1,1,1]
 # Preserve original arrays/binary block and source diffuse image/texture metadata exactly.
 for k in ["animations","nodes","skins","scenes","samplers"]:assert json.dumps(j[k],sort_keys=True)==frozen[k]
 for k in ["accessors","bufferViews","images","textures"]:
  old=json.loads(frozen[k]);assert j[k][:len(old)]==old
 for i,m in enumerate(j["meshes"]):
  cp=json.loads(json.dumps(m));cp["primitives"][0]["attributes"].pop("TANGENT");assert cp==original_mesh[i]
 assert buf[:len(basebin)]==basebin
 j["asset"]["extras"].update({"material_variant":"R004 source roles: explicit IQE tangent basis, source normalMap orientation, head MASK and additive glow; no original renderer/PBR parity","base_glb_sha256":GLB_PIN,"source_shader_sha256":"deb71d166eac9e79e20ba0393b8d6a9163bb1354be687bd4736a48ad81b47b71","specular_source_held":True,"diffuse_only":False})
 while len(buf)%4:buf.append(0)
 j["buffers"][0]["byteLength"]=len(buf)
 jj=json.dumps(j,separators=(",",":"),allow_nan=False).encode();jj+=b" "*((-len(jj))%4)
 out=struct.pack("<III",0x46546c67,2,28+len(jj)+len(buf))+struct.pack("<II",len(jj),0x4e4f534a)+jj+struct.pack("<II",len(buf),0x004e4942)+buf
 # No partial overwrite; both paths new.
 with a.out.open("xb") as f:f.write(out)
 with a.witness_json.open("x") as f:json.dump({"base_sha256":GLB_PIN,"variant_sha256":sha(out),"source_roles":witness,"texture_metadata":j["images"][2:],"head_alpha_cutoff":128/255},f,separators=(",",":"))
 print(json.dumps({"status":"R004_SOURCE_MATERIAL_VARIANT_NATIVE_HOLD","sha256":sha(out),"bytes":len(out),"original_buffer_prefix_bytes":len(basebin),"original_accessors_unchanged":original_accessor_count,"source_normal_green_unchanged":True,"specular_held":True,"native_tangent_alpha_shader_parity":False,"witness_sha256":sha(a.witness_json.read_bytes())}))
if __name__=="__main__":main()
