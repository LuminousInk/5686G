extends SceneTree
# Pixelhouse exact original legacy FBX clips. Godot 4.6 native Mobile preview only.
# --path <private diagnostic>/ --rendering-method mobile --resolution 640x480 --script res://capture_pixelhouse.gd -- <absolute exact original ZIP> <new absolute output directory>
const W = 640
const H = 480
const FPS = 12
const SHA_ZIP = "062733d16d1ac3146fd82de55ffadb71ab09fcad119c2f8002edae50b9d2a880"
const SHA_D = "1f95f5f06ec5c2b7bf0c8225217c59b0b5900d690b6ed8144ef54a1cebab78ff"
const PINS = {
 "walk": ["b5a2f11c36432ec88a8aebf5e33cd79fe470d42e5f7ca98d6801bdec3a2c4bd9",1.433333333,56,1],
 "fury": ["aa105d2165e3586ac995e48bceda9159a7f092b8c0a18352ceae0e2596be5076",2.566666667,59,2],
 "dead": ["bdd27d11c1c0e9b5fe799c4f13e86efc216f29c5ed6dde38b838814865888d9a",4.2,53,2]
}
var failed = false
func require(ok: bool, note: String) -> bool:
 if not ok:
  failed = true
  push_error("HOLD: "+note)
 return ok
func _initialize() -> void:
 call_deferred("run")
func tri_count(m: MeshInstance3D) -> int:
 var result = 0
 for i in m.mesh.get_surface_count():
  var a = m.mesh.surface_get_arrays(i)
  var ix = a[Mesh.ARRAY_INDEX]
  result += int(ix.size()/3) if not ix.is_empty() else int(a[Mesh.ARRAY_VERTEX].size()/3)
 return result
func pose_at(p: AnimationPlayer, s: Skeleton3D, t: float) -> Array[Transform3D]:
 p.seek(t,true)
 s.force_update_all_bone_transforms()
 var q: Array[Transform3D] = []
 for i in s.get_bone_count():
  q.append(s.get_bone_global_pose(i))
 return q
func points_at(m: MeshInstance3D) -> Array[Vector3]:
 # Native GPU pose readback, not inferred rest AABB. No assignment to live body.
 var points: Array[Vector3] = []
 var baked=m.bake_mesh_from_current_skeleton_pose()
 if baked==null or baked.get_surface_count()!=m.mesh.get_surface_count():
  return points
 var tris=0
 for i in baked.get_surface_count():
  var a=baked.surface_get_arrays(i)
  var ix=a[Mesh.ARRAY_INDEX]
  var vs=a[Mesh.ARRAY_VERTEX]
  tris+=int(ix.size()/3) if not ix.is_empty() else int(vs.size()/3)
  for v in vs:
   points.append(m.global_transform*v)
 if tris!=3574:return []
 return points
func run() -> void:
 var args = OS.get_cmdline_user_args()
 if not require(args.size()==2,"exact ZIP and new output directory required"): quit(8);return
 var zip_path = args[0]
 var output = args[1]
 if not require(FileAccess.get_sha256(zip_path)==SHA_ZIP,"source ZIP pin"):quit(8);return
 if not require(not DirAccess.dir_exists_absolute(output) and not FileAccess.file_exists(output),"new output only"):quit(8);return
 if not require(RenderingServer.get_current_rendering_method()=="mobile" and DisplayServer.get_name()!="headless","actual visible Mobile renderer"):quit(8);return
 root.size = Vector2i(W,H)
 var tex_path = "res://assets/difusse.jpg"
 if not require(FileAccess.get_sha256(tex_path)==SHA_D,"authored diffuse bytes"):quit(8);return
 var tex = load(tex_path) as Texture2D
 if not require(tex!=null and tex.get_width()==2048 and tex.get_height()==2048,"authored diffuse decode"):quit(8);return
 var world = Node3D.new()
 root.add_child(world)
 var en = WorldEnvironment.new()
 en.environment = Environment.new()
 en.environment.background_mode = Environment.BG_COLOR
 en.environment.background_color = Color(.065,.073,.08)
 en.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
 en.environment.ambient_light_color = Color(.7,.76,.82)
 en.environment.ambient_light_energy = .62
 world.add_child(en)
 var cam = Camera3D.new()
 cam.projection = Camera3D.PROJECTION_ORTHOGONAL
 cam.current = true
 world.add_child(cam)
 var light = DirectionalLight3D.new()
 light.light_energy=1.25
 light.shadow_enabled=false
 world.add_child(light)
 var fill = DirectionalLight3D.new()
 fill.light_energy=.5
 world.add_child(fill)
 var receipt = {"status":"HOLD-until-all-frames","source_zip_sha256":SHA_ZIP,"author":"Pixelhouse team","license":"CC BY 3.0; https://opengameart.org/content/zombie","renderer":"mobile","godot":Engine.get_version_info(),"fps":FPS,"resolution":[W,H],"visual_note":"original source geometry/rig/takes; one diagnostic diffuse-only role alias; normal/specular excluded; no added motion; no metric scale claim; no game-release claim","clips":[],"no_idle_run":true}
 var rows: Array[Dictionary] = []
 # Native import and one preregistered camera for each independently authored clip.
 for id in ["walk","fury","dead"]:
  var path="res://assets/"+id+".fbx"
  var pin=PINS[id]
  if not require(FileAccess.get_sha256(path)==pin[0],"exact "+id+" FBX bytes"):quit(8);return
  var packed=load(path) as PackedScene
  if not require(packed!=null,"native PackedScene "+id):quit(8);return
  var inst=packed.instantiate()
  world.add_child(inst)
  await process_frame
  var meshes=inst.find_children("*","MeshInstance3D",true,false)
  var skeletons=inst.find_children("*","Skeleton3D",true,false)
  var players=inst.find_children("*","AnimationPlayer",true,false)
  if not require(meshes.size()==pin[3] and skeletons.size()==1 and players.size()==1,id+" native scene role counts"):quit(8);return
  var body: MeshInstance3D
  for x in meshes:
   var m=x as MeshInstance3D
   if str(m.name)=="default" and tri_count(m)==3574:
    body=m
   elif str(m.name)=="Plane01" and tri_count(m)==2:
    m.visible=false
   else:
    require(false,id+" unexpected mesh role");quit(8);return
  var s=skeletons[0] as Skeleton3D
  var p=players[0] as AnimationPlayer
  if not require(body!=null and body.skin!=null and body.skin.get_bind_count()==44 and s.get_bone_count()==57,id+" body/rig pins"):quit(8);return
  if not require(p.get_animation_list().size()==1 and p.has_animation("Take 001"),id+" only original Take 001"):quit(8);return
  var a=p.get_animation("Take 001")
  if not require(absf(a.length-pin[1])<.0001 and a.get_track_count()==pin[2],id+" original take duration/tracks"):quit(8);return
  # Source body/skin are unmodified. Material override is a disclosed visual role alias.
  var material = StandardMaterial3D.new()
  material.albedo_texture=tex
  material.roughness=.78
  material.normal_enabled=false
  material.metallic=0.0
  body.material_override=material
  p.play("Take 001")
  p.advance(0)
  p.pause()
  var start=pose_at(p,s,0.0)
  var mid=pose_at(p,s,a.length*.5)
  var changed=0
  for i in s.get_bone_count():
   if start[i].origin.distance_to(mid[i].origin)>.00005 or start[i].basis.get_rotation_quaternion().angle_to(mid[i].basis.get_rotation_quaternion())>.001:
    changed+=1
  if not require(changed==57,id+" actual midpoint bone motion"):quit(8);return
  pose_at(p,s,0.0)
  # Raw source mesh is x-thin, y-wide, z-tall. Creator preview front is source -X.
  # Choose diagnostic camera using actual native mapped body basis, not object rotation.
  var basis=body.global_transform.basis.orthonormalized()
  var front=(-basis.x-basis.y*.14+basis.z*.08).normalized()
  var up=basis.z.normalized()
  var right=up.cross(front).normalized()
  up=front.cross(right).normalized()
  var lo=Vector3(INF,INF,INF)
  var hi=Vector3(-INF,-INF,-INF)
  var frame_count=int(ceil(a.length*FPS))
  var times: Array[float]=[]
  var pose_geometry_hashes: Array[String]=[]
  for frame in range(frame_count):
   var t=minf(float(frame)/FPS,a.length)
   times.append(t)
   pose_at(p,s,t)
   await process_frame
   await RenderingServer.frame_post_draw
   var pts=points_at(body)
   if not require(pts.size()>=1810,id+" native baked skinned points"):quit(8);return
   var packed_positions=PackedVector3Array(pts)
   pose_geometry_hashes.append(packed_positions.to_byte_array().hex_encode().sha256_text())
   for pt in pts:
    var pr=Vector3(pt.dot(right),pt.dot(up),pt.dot(front))
    lo=Vector3(minf(lo.x,pr.x),minf(lo.y,pr.y),minf(lo.z,pr.z))
    hi=Vector3(maxf(hi.x,pr.x),maxf(hi.y,pr.y),maxf(hi.z,pr.z))
  if not require(pose_geometry_hashes[0]!=pose_geometry_hashes[int(pose_geometry_hashes.size()/2)],id+" native baked start/mid deformed geometry differs"):quit(8);return
  var center=(hi+lo)*.5
  var target=right*center.x+up*center.y+front*center.z
  var size=maxf(hi.y-lo.y,(hi.x-lo.x)*float(H)/W)*1.42
  if not require(is_finite(size) and size>.01,id+" finite camera bounds"):quit(8);return
  var transforms={"body_global":str(body.global_transform),"skeleton_global":str(s.global_transform),"body_aabb":str(body.get_aabb()),"source_front_diagnostic":str(front),"source_up_diagnostic":str(up),"baked_skinned_aabb_projected":str(AABB(lo,hi-lo))}
  inst.visible=false
  rows.append({"id":id,"inst":inst,"body":body,"s":s,"p":p,"duration":a.length,"tracks":a.get_track_count(),"changed":changed,"times":times,"geometry_hashes":pose_geometry_hashes,"target":target,"front":front,"up":up,"size":size,"transforms":transforms,"sha":pin[0]})
 var shared_size=0.0
 for row in rows:shared_size=maxf(shared_size,row["size"])
 if not require(DirAccess.make_dir_absolute(output)==OK,"new output directory"):quit(8);return
 for row in rows:
  var id: String=row["id"]
  var inst: Node3D=row["inst"]
  var s: Skeleton3D=row["s"]
  var p: AnimationPlayer=row["p"]
  var target: Vector3=row["target"]
  var front: Vector3=row["front"]
  var up: Vector3=row["up"]
  inst.visible=true
  cam.size=shared_size
  cam.near=.001
  cam.far=maxf(100.0,shared_size*50)
  cam.position=target+front*shared_size*3
  cam.look_at(target,up)
  light.position=target+(front+up*.65)*shared_size*2
  light.look_at(target,up)
  fill.position=target+(front-up*.2+up.cross(front)*.8)*shared_size*2
  fill.look_at(target,up)
  var frames: Array[Dictionary]=[]
  var clipdir=output.path_join(id)
  if not require(DirAccess.make_dir_absolute(clipdir)==OK,id+" fresh frame directory"):quit(8);return
  for i in range(row["times"].size()):
   var t: float=row["times"][i]
   pose_at(p,s,t)
   await process_frame
   await RenderingServer.frame_post_draw
   var img=root.get_texture().get_image()
   if not require(img!=null and img.get_width()==W and img.get_height()==H,id+" actual framebuffer"):quit(8);return
   var filename="f%03d.png"%i
   var path=clipdir.path_join(filename)
   if not require(img.save_png(path)==OK and FileAccess.file_exists(path),id+" actual frame "+filename):quit(8);return
   frames.append({"file":id+"/"+filename,"source_time":t,"preflight_native_deformed_geometry_hash":row["geometry_hashes"][i],"sha256":FileAccess.get_sha256(path)})
  receipt.clips.append({"source_role":id,"native_name":"Take 001","duration_s":row["duration"],"tracks":row["tracks"],"triangles":3574,"bones":57,"skin_binds":44,"changed_bones_midpoint":row["changed"],"source_fbx_sha256":row["sha"],"native_hierarchy":row["transforms"],"camera_ortho_size":shared_size,"frame_count":frames.size(),"frames":frames,"plane_demo_hidden":id!="walk"})
  inst.visible=false
 receipt.status="ACTUAL_NATIVE_ORIGINAL_THREE_CLIPS_FRAME_CAPTURE_PASS_ART_REVIEW_PENDING"
 var fp=FileAccess.open(output.path_join("capture_receipt.json"),FileAccess.WRITE)
 if not require(fp!=null,"receipt output"):quit(8);return
 fp.store_string(JSON.stringify(receipt,"  "))
 fp.close()
 print("PIXELHOUSE_SOURCE_THREE_CLIPS_CAPTURE_PASS ",output)
 quit(0)
