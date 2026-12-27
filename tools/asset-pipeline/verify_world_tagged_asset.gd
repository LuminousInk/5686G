extends SceneTree

var source_path := ""
var expected := Vector3.ZERO
var tag := ""
const AXIS_TOL := Vector3(.02,.03,.02) # provisional 10% planning tolerance, minimum 2 cm; no scaling.
const FOOT_TOL := .02
const CENTER_TOL := .02
const TRIANGLE_CAP := 50000
const RESOLVER = preload("res://src/world/asset_tag_resolver.gd")
var failures: Array[String] = []
var report: Dictionary = {}
var output_path := ""

func _initialize() -> void:
	call_deferred("_run")

func claim(ok: bool, text: String) -> void:
	if not ok:
		failures.append(text)

func _json(path: String) -> Variant:
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null:
		return null
	return JSON.parse_string(file.get_as_text())

func _item(path: String, id: String) -> Dictionary:
	var zone: Variant = _json(path)
	if not zone is Dictionary:
		return {}
	for item: Dictionary in zone.get("objects",[]):
		if item.get("id")==id:
			return item
	return {}

func xyz(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

func _bound(nodes: Array[Node]) -> Dictionary:
	var merged := AABB()
	var has_box := false
	var faces := 0
	var instance_count := 0
	var surface_count := 0
	var materials := {}
	var texture_receipts := {}
	for node: Node in nodes:
		claim(node.get_script()==null,"imported script: "+str(node.name))
		claim(node is Node3D,"non-Node3D imported node "+str(node.name))
		claim(not (node is CollisionObject3D or node is CollisionShape3D or node is CollisionPolygon3D or node is NavigationRegion3D or node is Skeleton3D or node is AnimationPlayer or node is Camera3D or node is Light3D or node is AudioStreamPlayer3D or node is GPUParticles3D or node is CPUParticles3D),"non-visual static node "+str(node.name))
		if not node is MeshInstance3D:
			continue
		var mesh_node := node as MeshInstance3D
		claim(mesh_node.mesh!=null,"null imported mesh")
		if mesh_node.mesh==null:
			continue
		instance_count+=1
		mesh_node.force_update_transform()
		var box: AABB=mesh_node.global_transform*mesh_node.get_aabb()
		merged=merged.merge(box) if has_box else box
		has_box=true
		var mesh: Mesh=mesh_node.mesh
		for surface: int in range(mesh.get_surface_count()):
			surface_count+=1
			claim(mesh.surface_get_primitive_type(surface)==Mesh.PRIMITIVE_TRIANGLES,"nontriangle imported surface")
			var arrays: Array=mesh.surface_get_arrays(surface)
			if arrays.size()<=Mesh.ARRAY_INDEX or arrays[Mesh.ARRAY_VERTEX]==null:
				claim(false,"missing vertex arrays")
				continue
			var vertices: int=arrays[Mesh.ARRAY_VERTEX].size()
			var indices: Variant=arrays[Mesh.ARRAY_INDEX]
			var count: int=vertices if indices==null or indices.size()==0 else indices.size()
			claim(count%3==0,"invalid triangle array count")
			faces+=int(count/3)
			var mat: Material=mesh_node.get_active_material(surface)
			claim(mat is BaseMaterial3D,"expected native standard/ORM visual material")
			if not mat is BaseMaterial3D:
				continue
			var key := str(mat.get_instance_id())
			if materials.has(key):
				continue
			materials[key]={"name":mat.resource_name,"class":mat.get_class()}
			for info: Dictionary in mat.get_property_list():
				if info.type!=TYPE_OBJECT:
					continue
				var value: Variant=mat.get(info.name)
				if not value is Texture2D:
					continue
				var tex := value as Texture2D
				var tk:=str(tex.get_instance_id())
				var dims:=Vector2i(tex.get_width(),tex.get_height())
				claim(dims.x>0 and dims.y>0 and dims.x<=2048 and dims.y<=2048,"texture dimension exceeds 2K or invalid: "+str(dims))
				if not texture_receipts.has(tk):
					var decoded: Image=tex.get_image()
					claim(decoded!=null and not decoded.is_empty(),"native texture data decode unavailable")
					if decoded!=null and not decoded.is_empty():
						claim(decoded.get_size()==dims,"decoded texture dimension differs")
					texture_receipts[tk]={"name":tex.resource_name,"class":tex.get_class(),"pixels":[dims.x,dims.y],"decoded":decoded!=null and not decoded.is_empty(),"bindings":[]}
				texture_receipts[tk].bindings.append({"material":mat.resource_name,"property":str(info.name)})
	claim(has_box and instance_count>0 and faces>0 and faces<=TRIANGLE_CAP,"invalid or excessive imported geometry")
	return {"min":xyz(merged.position),"max":xyz(merged.end),"size":xyz(merged.size),"center":xyz(merged.get_center()),"triangles":faces,
		"mesh_instances":instance_count,"surfaces":surface_count,"materials":materials.values(),"textures":texture_receipts.values()}

func _descendants(n: Node, result: Array[Node]) -> void:
	result.append(n)
	for child: Node in n.get_children():
		_descendants(child,result)

func _collision(body: Node3D) -> Dictionary:
	claim(body is StaticBody3D,"resolver must preserve StaticBody3D")
	var c: Array[Node]=body.find_children("*","CollisionShape3D",true,false)
	claim(c.size()==1,"resolver must have one collider")
	if c.size()!=1:
		return {}
	var hit := c[0] as CollisionShape3D
	claim(hit.shape is BoxShape3D,"collider must remain original BoxShape3D")
	if not hit.shape is BoxShape3D:
		return {}
	var shape := hit.shape as BoxShape3D
	claim(shape.size.is_equal_approx(expected) and hit.position.is_equal_approx(Vector3(0,expected.y*.5,0)),"fallback collider size/center changed")
	claim(body.scale.is_equal_approx(Vector3.ONE) and is_zero_approx(body.rotation.y),"authored body pose changed")
	return {"type":"BoxShape3D","size":xyz(shape.size),"position":xyz(hit.position),"scale":xyz(body.scale),"yaw":body.rotation.y}

func _finish() -> void:
	report["failures"]=failures
	report["status"]="PASS_NATIVE_LOCAL_IMPORT_COLLIDER_FIT_ONLY" if failures.is_empty() else "HOLD"
	report["production_adoption"]=false
	report["actual_visual_screenshot"]=false
	var file:=FileAccess.open(output_path,FileAccess.WRITE)
	if file!=null:
		file.store_string(JSON.stringify(report,"  "))
	print(JSON.stringify(report,"  "))
	quit(0 if failures.is_empty() and file!=null else 2)

func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2:
		push_error("expected verified asset LS tag and isolated report path")
		quit(2)
		return
	tag=args[0]
	output_path=args[1]
	var intake: Variant=_json("res://tools/asset-pipeline/verified_world_intake.json")
	if not intake is Dictionary:
		push_error("verified intake manifest missing")
		quit(2)
		return
	var asset: Dictionary={}
	for entry in intake.get("assets",[]):
		if entry.ls_tag==tag:
			asset=entry
			break
	if asset.is_empty() or asset.get("license")!="CC0-1.0":
		push_error("unknown verified CC0 tag")
		quit(2)
		return
	var dim: Array=asset.candidate_fallback_size_m
	expected=Vector3(dim[0],dim[1],dim[2])
	source_path="res://"+String(asset.target_path).trim_prefix("src/")
	var approved_sha: String=asset.derived_sha256
	report={"engine":Engine.get_version_info(),"source_sha256":approved_sha,"slot":tag,"fallback_dimensions_m":xyz(expected),"max_axis_error_m":xyz(AXIS_TOL),"no_auto_scale":true,"instances":[]}
	claim(str(Engine.get_version_info().get("major"))=="4" and str(Engine.get_version_info().get("minor"))=="6","Godot 4.6 required")
	claim(FileAccess.get_sha256(source_path)==approved_sha,"local asset SHA mismatch")
	claim(ResourceLoader.exists(source_path,"PackedScene"),"resource not imported as PackedScene")
	var manifest: Variant=_json("res://content/assets/archive_manifest.json")
	claim(manifest is Dictionary,"manifest absent")
	if not manifest is Dictionary or not failures.is_empty():
		_finish()
		return
	var ref: Dictionary=manifest.get("references",{}).get(tag,{})
	claim(ref.get("tier")=="C" and ref.get("provider_id")==asset.provider_id,"archive reference mismatch")
	for binding: String in asset.bindings:
		var pair: PackedStringArray=binding.split(":")
		claim(pair.size()==2,"invalid exact binding")
		if pair.size()!=2:
			continue
		var instance_id: String=pair[0].get_file().get_basename()+"_"+pair[1]
		var item:=_item("res://"+pair[0],pair[1])
		claim(not item.is_empty(),"exact zone item missing")
		if item.is_empty():
			continue
		claim(item.get("instance_id")==instance_id and item.get("ls_tag")==tag and item.get("asset_tag")==asset.asset_tag and item.get("mesh_path")==source_path and item.get("collision")=="static_box","source zone tag mismatch")
		var fg: Dictionary=item.get("fallback_greybox",{})
		claim(fg.get("size")==dim and fg.get("bottom_at_local_y0")==true,"source fallback mismatch")
		var pose: Dictionary=item.get("transform",{})
		var sc: Array=pose.get("scale",[])
		claim(absf(float(pose.get("rot_y",999.0)))<.0001 and sc.size()==3 and Vector3(float(sc[0]),float(sc[1]),float(sc[2])).is_equal_approx(Vector3.ONE),"source orientation or scale mismatch")
		var off = RESOLVER.new(manifest)
		off.mounted.clear() # isolated fallback control only, no real source change.
		var baseline: Node3D=off.create(item)
		root.add_child(baseline)
		var baseline_collider:=_collision(baseline)
		claim(baseline.get_meta("placeholder_pending")==true and baseline.get_meta("resolved_path")=="","fallback source failed")
		var baseline_bound:=baseline.get_node("VisualRoot").get_child(0) as MeshInstance3D
		claim(baseline_bound!=null and baseline_bound.get_aabb().size.is_equal_approx(expected),"original fallback mesh dimension changed")
		baseline.free()
		var on = RESOLVER.new(manifest)
		claim(on.lookup(item)==source_path,"resolver did not select intended exact local asset")
		var candidate: Node3D=on.create(item)
		root.add_child(candidate)
		var candidate_collider:=_collision(candidate)
		claim(candidate_collider==baseline_collider,"candidate collider differs from exact source fallback")
		claim(candidate.get_meta("placeholder_pending")==false and candidate.get_meta("resolved_path")==source_path,"tag resolver did not attach source path")
		var vis:=candidate.get_node("VisualRoot") as Node3D
		claim(vis.get_child_count()==1 and vis.transform==Transform3D.IDENTITY,"non-original VisualRoot transform or child count")
		var nodes: Array[Node]=[]
		_descendants(vis,nodes)
		var result:=_bound(nodes)
		var d:=Vector3(result.size[0],result.size[1],result.size[2])
		var center:=Vector3(result.center[0],result.center[1],result.center[2])
		var e: Vector3=(d-expected).abs()
		claim(e.x<=AXIS_TOL.x and e.y<=AXIS_TOL.y and e.z<=AXIS_TOL.z,"source visual dimensions don't fit original fallback; HOLD without scaling")
		claim(absf(result.min[1])<=FOOT_TOL,"source feet/origin offset exceeds 2 cm")
		claim(absf(center.x)<=CENTER_TOL and absf(center.z)<=CENTER_TOL,"source horizontal origin off center")
		result["axis_error_m"]=xyz(e)
		result["instance_id"]=instance_id
		result["candidate_collider"]=candidate_collider
		result["baseline_collider"]=baseline_collider
		report.instances.append(result)
		candidate.free()
	claim(FileAccess.get_sha256(source_path)==approved_sha,"source file changed")
	_finish()
