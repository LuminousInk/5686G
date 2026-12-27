extends SceneTree
# Semantic receipt for fresh Godot native cache; no reimport, render, resource writes.
const SOURCE="bdd27d11c1c0e9b5fe799c4f13e86efc216f29c5ed6dde38b838814865888d9a"
const LOCAL_CACHE="e6d65a3506fcd19d9800e99213e8f9d9f8ca11c9c67037b47aabcbf4c28b9994"
const DIFF="1f95f5f06ec5c2b7bf0c8225217c59b0b5900d690b6ed8144ef54a1cebab78ff"
func _initialize():call_deferred("run")
func fail(s:String):
 print("PIXELHOUSE_DEAD_SEMANTIC_HOLD "+s)
 quit(2)
func hash_v(v)->String:
 var c=HashingContext.new();c.start(HashingContext.HASH_SHA256);c.update(var_to_bytes(v));return c.finish().hex_encode()
func run():
 var args=OS.get_cmdline_user_args()
 if args.size()!=1 and args.size()!=3:fail("seed or verify <local receipt> <local receipt SHA>");return
 var seed=args[0]=="seed"
 if (seed and args.size()!=1) or (not seed and (args[0]!="verify" or args.size()!=3)):
  fail("exact mode");return
 var source_path="res://assets/dead.fbx"
 var raw_sha=FileAccess.get_sha256(source_path)
 var diffuse_sha=FileAccess.get_sha256("res://assets/difusse.jpg")
 if raw_sha!=SOURCE or diffuse_sha!=DIFF:fail("raw original FBX/diffuse SHA");return
 var cfg=ConfigFile.new()
 if cfg.load(source_path+".import")!=OK:fail("actual import mapping");return
 var cache=String(cfg.get_value("remap","path",""))
 if not cache.begins_with("res://.godot/imported/") or not cache.ends_with(".scn") or String(cfg.get_value("deps","source_file",""))!=source_path or cfg.get_value("remap","importer","")!="scene" or cfg.get_value("remap","type","")!="PackedScene" or int(cfg.get_value("remap","importer_version",-1))!=1 or cache not in cfg.get_value("deps","dest_files",[]):
  fail("exact source-to-cache remap");return
 var cache_sha=FileAccess.get_sha256(cache)
 var md5_path=cache.trim_suffix(".scn")+".md5"
 if not FileAccess.file_exists(md5_path):fail("missing cache MD5 receipt");return
 var md5_text=FileAccess.get_file_as_string(md5_path)
 var raw_md5=FileAccess.get_md5(source_path)
 var cache_md5=FileAccess.get_md5(cache)
 if not md5_text.contains('source_md5="'+raw_md5+'"') or not md5_text.contains('dest_md5="'+cache_md5+'"'):
  fail("actual importer source and cache MD5 witness");return
 print("PIXELHOUSE_DEAD_CACHE_DIAGNOSTIC "+JSON.stringify({"raw_source_sha256":raw_sha,"raw_diffuse_sha256":diffuse_sha,"cache_path":cache,"actual_cache_sha256":cache_sha,"known_local_cache_sha256":LOCAL_CACHE,"cache_sha_matches_local":cache_sha==LOCAL_CACHE,"source_md5":raw_md5,"cache_md5":cache_md5,"cache_md5_receipt":md5_path,"raw_source_remap_exact":true}))
 if seed and cache_sha!=LOCAL_CACHE:
  fail("seed must use actual known original local cache");return
 var keys=cfg.get_section_keys("params")
 keys.sort()
 var params=[]
 for key in keys:params.append([key,cfg.get_value("params",key)])
 var ps=load(source_path) as PackedScene
 if ps==null:fail("native loaded mapped scene");return
 var inst=ps.instantiate();root.add_child(inst)
 await process_frame
 var ss=inst.find_children("*","Skeleton3D",true,false)
 var pp=inst.find_children("*","AnimationPlayer",true,false)
 var bodies=[]
 for m in inst.find_children("*","MeshInstance3D",true,false):
  if m.name=="default" and m.skin and m.skin.get_bind_count()==44:bodies.append(m)
 if bodies.size()!=1 or ss.size()!=1 or pp.size()!=1:
  fail("exact native source roles");return
 var m:MeshInstance3D=bodies[0]
 var sk:Skeleton3D=ss[0]
 var ap:AnimationPlayer=pp[0]
 if sk.get_bone_count()!=57 or ap.get_animation_list().size()!=1 or not ap.has_animation("Take 001") or m.mesh.get_surface_count()!=1:
  fail("exact source hierarchy/take");return
 var a=ap.get_animation("Take 001")
 if absf(a.length-4.19999980926514)>0.000001 or a.get_track_count()!=53:
  fail("exact source native take");return
 var arrays=m.mesh.surface_get_arrays(0)
 if arrays[Mesh.ARRAY_VERTEX].size()!=2169 or arrays[Mesh.ARRAY_INDEX].size()/3!=3574:
  fail("exact source native mesh");return
 var binds=[]
 for j in m.skin.get_bind_count():binds.append([m.skin.get_bind_name(j),m.skin.get_bind_bone(j),m.skin.get_bind_pose(j)])
 var rests=[]
 for j in sk.get_bone_count():rests.append([sk.get_bone_name(j),sk.get_bone_parent(j),sk.get_bone_rest(j),sk.get_bone_global_rest(j)])
 var tracks=[]
 for t in a.get_track_count():
  var ks=[]
  for k in a.track_get_key_count(t):
   ks.append([a.track_get_key_time(t,k),a.track_get_key_value(t,k),a.track_get_key_transition(t,k)])
  tracks.append([a.track_get_type(t),a.track_get_path(t),a.track_get_interpolation_type(t),a.track_is_enabled(t),ks])
 var transforms=[inst.transform,sk.global_transform,m.global_transform]
 var semantic={"import_params_sha256":hash_v(params),"all_surface_arrays_sha256":hash_v(arrays),"vertices_sha256":hash_v(arrays[Mesh.ARRAY_VERTEX]),"indices_sha256":hash_v(arrays[Mesh.ARRAY_INDEX]),"uv_sha256":hash_v(arrays[Mesh.ARRAY_TEX_UV]),"weights_sha256":hash_v(arrays[Mesh.ARRAY_WEIGHTS]),"bone_indices_sha256":hash_v(arrays[Mesh.ARRAY_BONES]),"normals_sha256":hash_v(arrays[Mesh.ARRAY_NORMAL]),"tangents_sha256":hash_v(arrays[Mesh.ARRAY_TANGENT]),"binds_sha256":hash_v(binds),"bone_rests_sha256":hash_v(rests),"original_animation_keys_sha256":hash_v([a.length,a.loop_mode,ap.root_node,tracks]),"source_scene_world_transforms_sha256":hash_v(transforms)}
 var equal=true
 var differences=[]
 if not seed:
  if FileAccess.get_sha256(args[1])!=args[2]:
   fail("exact local semantic receipt hash");return
  var reference=JSON.parse_string(FileAccess.get_file_as_string(args[1]))
  if not reference is Dictionary or reference.get("status")!="LOCAL_SEED_EXACT_DECODED_SOURCE_CACHE" or reference.get("raw_source_sha256")!=SOURCE or reference.get("actual_cache_sha256")!=LOCAL_CACHE:
   fail("known local cache semantic receipt");return
  for k in semantic:
   if semantic[k]!=reference.semantic[k]:
    equal=false
    differences.append({"field":k,"expected":reference.semantic[k],"actual":semantic[k]})
 print("PIXELHOUSE_DEAD_SEMANTIC_RECEIPT "+JSON.stringify({"status":"LOCAL_SEED_EXACT_DECODED_SOURCE_CACHE" if seed else ("HOSTED_DECODED_SEMANTIC_EXACT" if equal else "HOLD_HOSTED_DECODED_SEMANTIC_DIFFERENCE"),"raw_source_sha256":SOURCE,"raw_diffuse_sha256":DIFF,"local_reference_sha256":"" if seed else args[2],"actual_cache_path":cache,"actual_cache_sha256":cache_sha,"raw_import_source_md5":raw_md5,"cache_md5":cache_md5,"semantic":semantic,"differences":differences,"source_key_capture_gate_still_required":true,"no_native_source_mutation":true}))
 quit(0 if equal else 2)
