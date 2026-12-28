#!/usr/bin/env python3
"""Brazos four-layer staging gate. No asset acquisition, owner edit or deployment.
Usage: python tools/world_layers/validate_brazos_layers.py --base <exact b660 tree>
    --qc-dir <private QC receipts> --layer <layer.json> [--layer ...] [--plan-out <NEW file>]
    [--self-test] 
"""
from pathlib import Path
import argparse,hashlib,json,math,re,itertools
BASE="b660afa6eec0349d1b17e271ec54cdc5dc0c4b61"
ZONE_SHA="b56d71e06ba0fdad0b38cdb8cdd39969b1c3f27daaab18594f16aff00801f0ec"
ARCHIVE_SHA="445f6e006dbefff53e9652e5a690b35e7a219149b754847919aae0055f670d03"
CUTOUT_SHA="61b1a9a1871020a5e8a9544490a2feaa831baa31500468f625d690d747f4330a"
LAYERS=["roads","terrain_scatter","buildings","props"]
MODES={"existing_placeholder","reference_only","new_project_native"}
COLLISION={"none","static_box","segmented_static"}
RIGHTS_PRIVATE="HOLD_PRIVATE_QC_ONLY"
NATIVE_PASS={"NATIVE_WHOLE_FILE_PASS","NATIVE_PACK_PASS","NATIVE_SOURCE_PASS","NATIVE_EXACT_SOURCE_VERIFIED","SOURCE_NATIVE_PASS_PLACEHOLDER_RETAINED","PACK_NATIVE_PASS_MEMBER_FIT_PENDING","SOURCE_NATIVE_PASS_MEMBER_FIT_PASS"}
# Actual source authored access lane + existing route test. Width5 from actual depot access,
# foot radius .32 from fps_controller.gd + explicit .5 m conservative design reserve.
ROAD={"corridor_id":"authored_brazos_depot_access","polyline_xz_m":[[51,35],[63,35],[125,35],[224,35]],"half_width_m":5.,"clearance_m":0.5}
# Native existing exact cutout route samples terrain and real physics; static reservation
# is conservative centerline around the authored waypoints, not a fitted terrain map.
WALK_COMMON=[[106,-98],[96,-98],[96,-94],[86,-94],[86,-90],[91,-84],[100,-80],[107,20],[88,20],[88,35]]
WALKS=[[[119,35],[119,18]]+WALK_COMMON,[[106,35],[106,18]]+WALK_COMMON]
WALK_RADIUS=.82
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def need(v,msg):
 if not v:raise ValueError(msg)
def issha(x):return isinstance(x,str) and re.fullmatch("[0-9a-f]{64}",x) is not None
def num(x):return type(x) in (int,float) and math.isfinite(x)
def vec(x,n):return isinstance(x,list) and len(x)==n and all(num(v) for v in x)
def read(p):return json.loads(Path(p).read_text())
def base_load(base):
 need(sha(base/"content/zones/boneyard.json")==ZONE_SHA,"exact Boneyard source hash")
 need(sha(base/"content/assets/archive_manifest.json")==ARCHIVE_SHA,"exact owner archive manifest hash")
 need(sha(base/"src/tests/brazos_cutout.gd")==CUTOUT_SHA,"exact native route source hash")
 zone=read(base/"content/zones/boneyard.json")
 need(zone["id"]=="boneyard" and zone["xz"]==[0,0],"Boneyard local coordinates")
 by={x["instance_id"]:x for x in zone["objects"]}
 need(len(by)==len(zone["objects"])==14,"exact 14 baseline authored objects")
 return by
def evidence(qc):
 """Index only exact input manifest + actual same-run native pass (witness checks source SHA).
 Whole-file native load is NOT a mesh-group, placement or rights receipt."""
 if qc is None:return {}
 pairs=[]
 for f in sorted(qc.glob("native-input*.json")):
  suffix=f.stem.removeprefix("native-input")
  log=qc/("native"+suffix+".log")
  if log.is_file():pairs.append((f,log))
 r=qc/"native-repair-A-R001"
 if (r/"native-input-repair.json").is_file() and (r/"native.log").is_file():pairs.append((r/"native-input-repair.json",r/"native.log"))
 index={}
 for manifest,log in pairs:
  entries=read(manifest);by={str(x["id"]):x for x in entries}
  if len(entries)!=len(by):raise ValueError("duplicate source input IDs "+manifest.name)
  for line in log.read_text().splitlines():
   if not line.startswith("QC_NATIVE "):continue
   item=json.loads(line[len("QC_NATIVE "):]);row=by.get(str(item["id"]))
   if not row or not item.get("pass") or not issha(row.get("sha256")):continue
   if item.get("triangles",0)<=0 or item.get("triangles")!=row.get("declared_triangles") or not vec(item.get("extent"),3):continue
   key=(str(row["id"]),row["sha256"])
   rec={"tag":row.get("tag"),"triangles":item["triangles"],"meshes":item["meshes"],"surfaces":item["surfaces"],"native_extent":item["extent"],"proof_scope":"whole_file_only","manifest_sha256":sha(manifest),"log_sha256":sha(log)}
   if key in index:
    prev=index[key]
    need(all(prev[k]==rec[k] for k in ("triangles","meshes","surfaces","native_extent")),"source native receipt mismatch "+key[0])
    if rec["tag"] is None:rec["tag"]=prev["tag"]
   index[key]=rec
 return index
def equalvec(a,b):return vec(a,len(b)) and all(abs(x-y)<=1e-8 for x,y in zip(a,b))
def authored_bounds(o):
 sz=o["fallback_greybox"]["size"]
 y0=0. if o["fallback_greybox"].get("bottom_at_local_y0",True) else -sz[1]/2
 return [-sz[0]/2,y0,-sz[2]/2],[sz[0]/2,y0+sz[1],sz[2]/2]
def worldbox(i,lo=None,hi=None):
 lo=i["bounds_local_min_m"] if lo is None else lo;hi=i["bounds_local_max_m"] if hi is None else hi
 need(vec(lo,3) and vec(hi,3) and all(a<b for a,b in zip(lo,hi)),"finite positive local box "+i["instance_id"])
 p=i["position_m"];s=i["scale"];y=math.radians(i["rotation_y_deg"]);c=math.cos(y);sn=math.sin(y)
 v=[]
 for x,h,z in itertools.product(*[[a,b] for a,b in zip(lo,hi)]):
  x*=s[0];h*=s[1];z*=s[2];v.append((p[0]+c*x+sn*z,p[1]+h,p[2]-sn*x+c*z))
 return tuple(min(q[k] for q in v) for k in range(3)),tuple(max(q[k] for q in v) for k in range(3))
def overlap(a,b):
 return all(min(a[1][k],b[1][k])-max(a[0][k],b[0][k])>1e-6 for k in range(3))
def hits_route(box,poly,r):
 # Conservative swept xz corridor via expanded AABB and line clipping; corner
 # square may overreject, never certifies clear a potentially overlapping corridor.
 lo=[box[0][0]-r,box[0][2]-r];hi=[box[1][0]+r,box[1][2]+r]
 for a,b in zip(poly,poly[1:]):
  enter,exit=0.,1.
  for k in range(2):
   d=b[k]-a[k]
   if abs(d)<1e-12:
    if not lo[k]<=a[k]<=hi[k]:enter=2.;break
   else:
    t0,t1=sorted(((lo[k]-a[k])/d,(hi[k]-a[k])/d));enter=max(enter,t0);exit=min(exit,t1)
  if enter<=exit:return True
 return False
def enrich_terrain(layer,log):
 need(layer.get("layer_id")=="terrain_scatter" and layer.get("instances")==[],"terrain source manifest must contain no invented instances")
 lines=[x for x in log.read_text().splitlines() if x.startswith("BRAZOS_TERRAIN_PASS ")]
 need(len(lines)==1,"exact actual terrain native result not found")
 r=json.loads(lines[0].split(" ",1)[1])
 need(r.get("baseline_route_samples")==188 and r.get("baseline_route_hits")==188 and r.get("route_exact_before_after_cleanup") is True and r.get("original_terrain_same") is True and r.get("native_overlay_freed") is True and r.get("original_sector_collision_nodes")==14,"terrain original source clearance result HOLD")
 rows=r["instances"]
 need(len(rows)==27 and r["triangles"]==81 and r["multimesh_nodes"]==1,"actual native terrain instance cardinality")
 layer=dict(layer);layer["terrain_native_receipt_sha256"]=sha(log);layer["accepted_instances"]=rows
 layer["integration_entrypoint"]="res://world_layers/terrain/scatter.gd"
 layer["instances"]=[dict(x,placement_mode="new_project_native",rights_status="PROJECT_NATIVE",road_exclusion=True) for x in rows]
 return layer
def prop_evidence(log):
 if log is None:return {}
 text=log.read_text().splitlines()
 finals=[json.loads(x.split(" ",1)[1]) for x in text if x.startswith("BRAZOS_PROP_NATIVE_TOTAL ")]
 need(len(finals)==1 and finals[0].get("pass")==45 and finals[0].get("fail")==0,"actual props group native gate unavailable")
 groups={};fits={}
 for line in text:
  if line.startswith("BRAZOS_PROP_GROUP "):
   r=json.loads(line.split(" ",1)[1]);groups[r["id"]]=r
  if line.startswith("BRAZOS_PROP_FIT "):
   r=json.loads(line.split(" ",1)[1]);fits[r["id"]]=r
 need(set(groups)==set(fits)==set(finals[0]["private_fits"]),"exact native group/fit IDs")
 return {id:{"group":g,"fit":fits[id],"proof_sha256":sha(log)} for id,g in groups.items()}
def validate(base,by,layers,index,props=None,layer_roots=None):
 layer_roots={} if layer_roots is None else layer_roots
 props={} if props is None else props
 source_claim_holds=[]
 ids=set();owners={};placements=[];references=[];new_colliders=[];reservations=[ROAD];names=set()
 baseline=[]
 for id,o in by.items():
  if o["collision"]!="static_box":continue
  lo,hi=authored_bounds(o);t=o["transform"]
  q={"instance_id":id,"position_m":t["pos"],"rotation_y_deg":t["rot_y"],"scale":t["scale"],"bounds_local_min_m":lo,"bounds_local_max_m":hi}
  baseline.append((id,worldbox(q)))
 for layer in layers:
  name=layer["layer_id"]
  need(layer.get("schema")=="brazos-layer-v1" and layer.get("base_commit")==BASE and name in LAYERS and name not in names,"invalid/duplicate layer "+str(name));names.add(name)
  need(isinstance(layer.get("instances"),list),"instances required "+name)
  if layer.get("road_corridors"):
   need(name=="roads","only roads owns corridor reservations")
   for r in layer["road_corridors"]:
    need(isinstance(r.get("corridor_id"),str) and isinstance(r.get("polyline_xz_m"),list) and len(r["polyline_xz_m"])>=2 and all(vec(p,2) for p in r["polyline_xz_m"]) and num(r.get("half_width_m")) and r["half_width_m"]>0 and num(r.get("clearance_m")) and r["clearance_m"]>=0,"invalid road corridor")
    reservations.append(r)
  for a in layer.get("existing_anchors",[]):
   aid=a.get("authored_instance_id");need(aid in by and a.get("unchanged") is True,"unknown existing anchor")
   o=by[aid];need(a.get("position_m")==o["transform"]["pos"] and a.get("fallback_size_m")==o["fallback_greybox"]["size"] and a.get("collision_role")==o["collision"],"existing anchor changed "+aid)
  for i in layer["instances"]:
   id=i.get("instance_id");mode=i.get("placement_mode")
   need(isinstance(id,str) and id and id not in ids and mode in MODES,"duplicate/invalid instance "+str(id));ids.add(id)
   source=str(i.get("source_id",""))
   need(source and not any(k in i for k in ("source_path","private_path","download_url")),"no private binary locations "+id)
   need(i.get("collision_role") in COLLISION and (isinstance(i.get("road_exclusion"),bool) or (mode=="existing_placeholder" and i.get("road_exclusion")=="preserve_existing_footprint")),"collision and road role missing "+id)
   need(vec(i.get("position_m"),3) and vec(i.get("scale"),3) and all(v>0 for v in i["scale"]) and num(i.get("rotation_y_deg")),"finite local transform "+id)
   box=worldbox(i)
   # Raw source IDs (Roblox) are metadata reference only: exact QC and group remain separate.
   if source.isdigit():
    digest=i.get("source_sha256")
    need(digest is None or issha(digest),"invalid source SHA "+id)
    if digest is None:
     if id in props:digest=props[id]["fit"]["source_sha256"]
     else:
      candidates=[q for (sid,q) in index if sid==source]
      if len(candidates)==1:digest=candidates[0]
    need(i.get("rights_status")==RIGHTS_PRIVATE and mode!="new_project_native","private QC cannot become placed source "+id)
    evidence_row=index.get((source,digest))
    if i.get("native_status") in NATIVE_PASS:
     need(evidence_row is not None or digest is None,"unverified native whole-file claim "+id)
     if evidence_row is None:source_claim_holds.append(id)
     if i.get("source_tag") is not None and evidence_row["tag"] is not None:need(i["source_tag"]==evidence_row["tag"],"source tag mismatch "+id)
    group=i.get("source_group") or {"status":"HOLD_REFERENCE_ONLY"}
    need(isinstance(group,dict) and group.get("status") in ("HOLD_REFERENCE_ONLY","NATIVE_EXACT_GROUP_VERIFIED"),"source group disposition required "+id)
    if group["status"]=="NATIVE_EXACT_GROUP_VERIFIED":
     # A native whole-pack load cannot authorize a group claim: exact separate receipt required.
     proof=props.get(id);pin=group.get("proof_sha256")
     need(issha(pin),"missing separate group proof hash "+id)
     if proof is None:source_claim_holds.append(id)
     else:
      g,f=proof["group"],proof["fit"]
      need(proof["proof_sha256"]==pin and f["source_sha256"]==digest and g["index"]==group.get("gltf_node_index") and g["node_name"]==group.get("gltf_node_name") and g["triangles"]==group.get("source_triangle_count") and g["rows"]==group.get("source_vertex_rows"),"exact source group proof mismatch "+id)
   if mode=="existing_placeholder":
    aid=i.get("authored_instance_id");need(aid in by and aid not in owners,"authored placeholder already owned/missing "+str(aid));owners[aid]=name
    o=by[aid];t=o["transform"];lo,hi=authored_bounds(o)
    need(equalvec(i["position_m"],t["pos"]) and equalvec(i["scale"],t["scale"]) and abs(i["rotation_y_deg"]-t["rot_y"])<=1e-8 and equalvec(i["bounds_local_min_m"],lo) and equalvec(i["bounds_local_max_m"],hi) and i["collision_role"]==o["collision"],"authored placeholder transform/bounds/collision changed "+aid)
    placements.append({"layer_id":name,"instance_id":id,"authored_instance_id":aid,"placement_mode":mode})
   elif mode=="reference_only":
    need(i["collision_role"]=="none","reference cannot add collision "+id);references.append({"layer_id":name,"instance_id":id})
   else:
    need(not source.isdigit() and i.get("rights_status") in ("PROJECT_NATIVE","project_native_original_geometry") and i.get("road_exclusion") is True,"new project-native placement must reserve route "+id)
    entry=layer.get("integration_entrypoint")
    need(isinstance(entry,str) and entry.startswith("res://world_layers/"+("terrain" if name=="terrain_scatter" else name)+"/") and ".." not in Path(entry).parts and entry.endswith(".gd"),"separate actual layer entrypoint missing "+id)
    path=layer_roots.get(name,base)/"src"/entry.removeprefix("res://")
    need(path.is_file(),"integration entrypoint source absent "+id)
    if name=="buildings":need(sha(path)==i.get("source_sha256"),"exact project-native building source SHA mismatch "+id)
    if i["collision_role"]=="static_box":new_colliders.append((id,box))
    elif i["collision_role"]=="segmented_static":
     boxes=i.get("collision_boxes")
     need(isinstance(boxes,list) and boxes,"exact segmented collision boxes required "+id)
     for k,part in enumerate(boxes):new_colliders.append((id+"#"+str(k),worldbox(i,part["local_min_m"],part["local_max_m"])))
    placements.append({"layer_id":name,"instance_id":id,"placement_mode":mode})
 # Not redraw existing roads/route or alter baseline collisions; protect only additions.
 for id,b in new_colliders:
  for r in reservations:need(not hits_route(b,r["polyline_xz_m"],r["half_width_m"]+r["clearance_m"]),f"{id} overlaps road reservation {r['corridor_id']}")
  for p in WALKS:need(not hits_route(b,p,WALK_RADIUS),id+" overlaps authored Cutout foot route")
  for old,a in baseline:need(not overlap(a,b),id+" overlaps authored collider "+old)
 for (i,a),(j,b) in itertools.combinations(new_colliders,2):
  if i.split("#")[0]!=j.split("#")[0]:need(not overlap(a,b),i+" overlaps separate layer/instance "+j)
 return {"schema":"brazos-integration-plan-v1","base_commit":BASE,"ordered_layers":[l for n in LAYERS for l in layers if l["layer_id"]==n],"placements":placements,"references":references,"new_colliders":len(new_colliders),"source_claim_holds":sorted(set(source_claim_holds)),"scope":"static conservative route/collision/source receipt gate only; actual native integration pending"}
def main():
 p=argparse.ArgumentParser();p.add_argument("--base",type=Path,required=True);p.add_argument("--qc-dir",type=Path);p.add_argument("--layer",type=Path,action="append",default=[]);p.add_argument("--plan-out",type=Path);p.add_argument("--terrain-native-log",type=Path);p.add_argument("--props-native-log",type=Path);p.add_argument("--layer-source-root",action="append",default=[],help="Optional read-only separate lane paths name=/existing/lane; combined copy default");p.add_argument("--self-test",action="store_true");a=p.parse_args()
 by=base_load(a.base);index=evidence(a.qc_dir)
 if a.self_test:
  # Existing actual authored slot, no fictitious native art.
  o=by["boneyard_vehicle_bay_02"];lo,hi=authored_bounds(o);t=o["transform"]
  row={"instance_id":"building:test-authored-slot","authored_instance_id":o["instance_id"],"placement_mode":"existing_placeholder","source_id":o["ls_tag"],"source_sha256":None,"rights_status":RIGHTS_PRIVATE,"native_status":"HOLD","position_m":t["pos"],"rotation_y_deg":t["rot_y"],"scale":t["scale"],"bounds_local_min_m":lo,"bounds_local_max_m":hi,"collision_role":o["collision"],"road_exclusion":True}
  l={"schema":"brazos-layer-v1","layer_id":"buildings","base_commit":BASE,"instances":[row]}
  assert len(validate(a.base,by,[l],index)["placements"])==1
  import copy
  bad=copy.deepcopy(l);bad["instances"][0]["position_m"][0]+=1
  try:validate(a.base,by,[bad],index);raise RuntimeError("changed baseline accepted")
  except ValueError:pass
  second=copy.deepcopy(l);second["layer_id"]="props";second["instances"][0]["instance_id"]="props:test-authored-slot"
  try:validate(a.base,by,[l,second],index);raise RuntimeError("double ownership accepted")
  except ValueError:pass
  assert hits_route(((95,0,34),(96,4,36)),ROAD["polyline_xz_m"],5.5)
  assert not hits_route(((90,0,60),(100,4,65)),ROAD["polyline_xz_m"],5.5)
  print("BRAZOS_STATIC_SELFTEST PASS baseline, modified-anchor rejection, duplicate ownership rejection, corridor in/out")
 if a.layer:
  layers=[read(x) for x in a.layer]
  if any(l.get("layer_id")=="terrain_scatter" for l in layers):
   need(a.terrain_native_log is not None,"actual terrain native receipt required")
   layers=[enrich_terrain(l,a.terrain_native_log) if l.get("layer_id")=="terrain_scatter" else l for l in layers]
  roots={}
  for arg in a.layer_source_root:
   name,sep,path=arg.partition("=");need(sep and name in LAYERS and name not in roots,"invalid separate lane root");roots[name]=Path(path)
  result=validate(a.base,by,layers,index,prop_evidence(a.props_native_log),roots)
  if a.plan_out:
   with a.plan_out.open("x") as f:json.dump(result,f,indent=2)
  print("BRAZOS_STATIC_LAYER_GATE",json.dumps({"layers":[l["layer_id"] for l in result["ordered_layers"]],"placements":len(result["placements"]),"reference_only":len(result["references"]),"added_colliders":result["new_colliders"],"exact_native_whole_files":len(index),"source_claim_holds":result["source_claim_holds"],"scope":result["scope"]}))
 else:
  print("BRAZOS_BASE_QC_INDEX",json.dumps({"authored":len(by),"exact_native_whole_files":len(index),"scope":"no layer validated"}))
if __name__=="__main__":main()

