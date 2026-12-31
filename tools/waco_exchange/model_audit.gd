extends SceneTree

# Run headless against a staged, already-imported game. Audit all seven sectors
# without drawing them together or claiming these totals represent one frame.
const Content = preload("res://content_path.gd")
const Resolver = preload("res://world/asset_tag_resolver.gd")
const BASELINE := {
	"waco_bridge":57, "fort_hood":30, "nukees":138, "stockyards":52,
	"comanche_peak":13, "paluxy":8, "dealey":34
}
const PREFIXES := [
	"waco_bridge_exchange_", "waco_bridge_strip_", "waco_bridge_evac_", "nukees_cotton_", "nukees_pump_", "nukees_fuel_pump_row_",
	"fort_hood_t51_pool_05", "fort_hood_relay_", "fort_hood_triage_", "dealey_payroll_", "dealey_approach_", "dealey_press_", "dealey_handoff_", "stockyards_brass_", "comanche_peak_transfer_",
	"comanche_peak_circuitry_06", "nukees_motor_ad_", "nukees_bike_129", "stockyards_counter_06",
	"stockyards_counter_18", "stockyards_syndicate_", "stockyards_clinic_", "paluxy_lookout_", "stockyards_roll_", "stockyards_freight_"
]
# These surfaces have a source color or emissive value instead of an albedo map.
const FLAT := {
	"LS-7D2326D8E1":["glass","red","lamp"],
	"LS-B2FB7274D1":["beacon","lamp","glass","mirror","red","rim.001","bolt.001"],
	"LS-81EF8A562C":["Contents"]
}
var models := {}
var meshes := {}
var materials := {}
var textures := {}
var normal_maps := {}
var opaque_blends := {}
var sizes := {}
var sectors := {}
var seen := {}
var failures := 0
var decoded_bytes := 0
var largest := 0
var reused := 0
var models_with_normals := 0
var models_with_lods := 0
var normal_placements := 0
var total := {nodes=0, surfaces=0, mapped=0, normal=0, lod=0, tris=0, far=0}
var unique := {surfaces=0, lod=0, tris=0, far=0}

func bad(msg: String) -> void:
	printerr("FAIL ",msg)
	failures+=1


func read_data(name: String) -> Dictionary:
	var data=JSON.parse_string(FileAccess.get_file_as_string(Content.file(name+".json")))
	if not data is Dictionary:
		bad("Missing or invalid "+name)
		return {}
	return data


static func selected(id: String) -> bool:
	for prefix in PREFIXES:
		if id.begins_with(prefix):
			return true
	return false


func check_texture(tex: Texture2D, code: String) -> void:
	if textures.has(tex):
		return
	textures[tex]=true
	var size:=maxi(tex.get_width(),tex.get_height())
	largest=maxi(largest,size)
	sizes[size]=sizes.get(size,0)+1
	if mini(tex.get_width(),tex.get_height())<=0 or size>2048:
		bad(code+" texture size "+str(tex.get_size()))
		return
	var image:=tex.get_image()
	if not image or not image.has_mipmaps():
		bad(code+" missing image or mipmaps "+tex.resource_path.get_file())
	else:
		decoded_bytes+=image.get_data_size()


func surface(geo: MeshInstance3D, index: int, code: String, record: Dictionary) -> void:
	var mesh:=geo.mesh
	var mat:=geo.get_active_material(index) as BaseMaterial3D
	if not mat:
		bad(code+" missing surface material")
		return
	materials[mat]=true
	var data:=RenderingServer.mesh_get_surface(mesh.get_rid(),index)
	var flags:int=data.format
	if data.primitive!=Mesh.PRIMITIVE_TRIANGLES or (flags & Mesh.ARRAY_FORMAT_NORMAL)==0:
		bad(code+" invalid geometry or missing normals")
	if mat.albedo_texture:
		record.mapped+=1
		if mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED and is_equal_approx(mat.albedo_color.a,1.0):
			if not mat.vertex_color_use_as_albedo and mat.albedo_texture.get_image().detect_alpha()==Image.ALPHA_NONE:
				opaque_blends[code]=true
		if (flags & Mesh.ARRAY_FORMAT_TEX_UV)==0:
			bad(code+" missing UVs")
		else:
			var uv:PackedVector2Array=mesh.surface_get_arrays(index)[Mesh.ARRAY_TEX_UV]
			var extent:=Rect2(uv[0],Vector2.ZERO)
			for point in uv:
				extent=extent.expand(point)
			if not extent.is_finite() or not extent.has_area():
				bad(code+" invalid UV range")
	elif mat.resource_name not in FLAT.get(code,[]):
		bad(code+" unmapped surface "+mat.resource_name)
	if mat.normal_enabled or mat.normal_texture:
		if not mat.normal_enabled or not mat.normal_texture or (flags & Mesh.ARRAY_FORMAT_TANGENT)==0:
			bad(code+" broken normal binding "+mat.resource_name)
		else:
			record.normal+=1
			normal_maps[mat.normal_texture]=true
			record.normals[mat.normal_texture]=true
			record.bound[mat]=mat.normal_texture.resource_path.get_file().get_basename()
	for slot in BaseMaterial3D.TEXTURE_MAX:
		var tex:=mat.get_texture(slot)
		if tex:
			check_texture(tex,code)
	var n:int=data.get("index_count",data.vertex_count)
	var last:=n
	var levels:Array=data.get("lods",[])
	if n<3 or n%3!=0:
		bad(code+" empty or incomplete triangles")
	elif not levels.is_empty():
		record.lod+=1
		var bytes:int=data.index_data.size()/n
		for level in levels:
			var next:int=level.index_data.size()/bytes
			if next<=0 or next%3!=0 or next>=last:
				bad(code+" invalid LOD indices")
			last=next
	record.tris+=n/3
	record.far+=last/3
	record.surfaces+=1


func packed_normals(path: String, bound: Dictionary) -> Vector2i:
	# Compare distinct source image bindings with active imported normal maps.
	var file:=FileAccess.open(path,FileAccess.READ)
	if not file or file.get_32()!=0x46546c67 or file.get_32()!=2 or file.get_32()!=file.get_length():
		bad("Missing or malformed source "+path)
		return Vector2i(-1,-1)
	var length:=file.get_32()
	if file.get_32()!=0x4e4f534a or length>file.get_length()-20:
		bad("Invalid GLB header "+path)
		return Vector2i(-1,-1)
	var gltf=JSON.parse_string(file.get_buffer(length).get_string_from_utf8())
	if not gltf is Dictionary:
		bad("Invalid GLB JSON "+path)
		return Vector2i(-1,-1)
	var images:={}
	# Godot can strip the _alpha suffix. Count by resource identity and image.
	var imported:=bound.values()
	var bindings:=0
	for mat in gltf.get("materials",[]):
		if mat.has("normalTexture"):
			var index:=int(mat.normalTexture.index)
			if index<0 or index>=gltf.get("textures",[]).size():
				bad("Bad normal texture index "+path)
				continue
			var source:=int(gltf.textures[index].get("source",-1))
			if source<0 or source>=gltf.get("images",[]).size():
				bad("Bad normal image index "+path)
				continue
			var name:String=gltf.images[source].get("name","")
			var expected:=path.get_file().get_basename()+"_"+name
			if not name.is_empty() and expected not in imported:
				bad("Mismatched imported normal map "+expected)
			imported.erase(expected)
			images[source]=true
			bindings+=1
	return Vector2i(images.size(),bindings)


func inspect_model(body: StaticBody3D, row: Dictionary) -> void:
	var path:String=row.mesh_path
	var code:=path.get_file().get_basename()
	var first:=not models.has(path)
	var rec:Dictionary=models.get(path,{nodes=0,surfaces=0,mapped=0,normal=0,lod=0,tris=0,far=0,uses=0,normals={},bound={},parts=[]})
	var nodes:=body.get_node("VisualRoot").find_children("*","MeshInstance3D",true,false)
	var bounds:=AABB()
	var parts:=[]
	for geo: MeshInstance3D in nodes:
		if not geo.mesh or not geo.mesh.get_surface_count() or geo.visibility_range_end<=0 or geo.lod_bias<=0:
			bad(code+" invalid mesh or cull range")
			continue
		var pose:=Transform3D.IDENTITY
		var parent:Node3D=geo
		while parent!=body:
			if not parent.visible:
				bad(code+" hidden visual")
			pose=parent.transform*pose
			parent=parent.get_parent()
		var box:=pose*geo.get_aabb()
		bounds=box if parts.is_empty() else bounds.merge(box)
		parts.append(geo.mesh)
		meshes[geo.mesh]=true
		for index in geo.mesh.get_surface_count():
			parts.append(geo.get_active_material(index))
			if first:
				surface(geo,index,code,rec)
	if first:
		models[path]=rec
		rec.parts=parts
		rec.nodes=nodes.size()
		if rec.mapped==0 or rec.tris==0:
			bad(code+" no textured geometry")
		if Vector2i(rec.normals.size(),rec.bound.size())!=packed_normals(path,rec.bound):
			bad(code+" GLB and imported normal counts differ")
		models_with_normals+=int(rec.normal>0)
		models_with_lods+=int(rec.lod>0)
		for k in unique:
			unique[k]+=rec[k]
	elif parts!=rec.parts:
		bad(code+" mesh or material resources not reused")
	else:
		reused+=1
	rec.uses+=1
	normal_placements+=int(rec.normal>0)
	for k in total:
		total[k]+=rec[k]
	var size:Array=row.fallback_greybox.size
	var error:=(bounds.size/Vector3(size[0],size[1],size[2])-Vector3.ONE).abs()
	var pivot:=bounds.get_center().abs()
	pivot.y=absf(bounds.position.y)
	if not bounds.is_finite() or error[error.max_axis_index()]>.10001 or pivot[pivot.max_axis_index()]>.02001:
		bad("Bounds or pivot "+row.instance_id)


func _initialize() -> void:
	var manifest:=read_data("assets/archive_manifest")
	if not manifest.has("references") or not manifest.has("slots"):
		quit(1)
		return
	var resolver:=Resolver.new(manifest)
	for zone in read_data("zones/sector_index").get("sectors",[]):
		var area:Dictionary=read_data("zones/"+zone.id)
		for row in area.get("objects",[]):
			var id:String=row.instance_id
			# Keep this census scoped to the original Iron placements. A shared
			# pickup or newer district asset cannot fill a missing Iron role.
			if not BASELINE.has(zone.id) or not selected(id):
				continue
			var path:=resolver.lookup(row)
			if seen.has(id) or path.is_empty() or path!=row.mesh_path:
				bad("Duplicate, missing or overridden "+id)
				continue
			seen[id]=true
			var code:=path.get_file().get_basename()
			# The Comanche Peak board preserves its original interaction and collision slot.
			if code!=row.ls_tag and not (id=="comanche_peak_circuitry_06" and code=="LS-CBDF58DC61" and row.ls_tag=="LS-7E904C6F73"):
				bad("Wrong component "+id)
			var actual:Dictionary=manifest.references.get(code,{})
			var original:Dictionary=manifest.references.get(row.ls_tag,{})
			if actual.is_empty() or actual.get("provider_id")!=original.get("provider_id"):
				bad("Wrong provider "+id)
			var body:=resolver.create(row) as StaticBody3D
			if not body or body.get_meta("placeholder_pending",true) or body.get_meta("resolved_path","")!=path:
				bad("Unresolved "+id)
			else:
				if body.scale!=Vector3.ONE or body.get_meta("instance_id","")!=id:
					bad("Scale or instance changed "+id)
				var hits:=body.find_children("*","CollisionShape3D",true,false)
				if hits.size()!=(0 if row.collision=="none" else 1):
					bad("Collision shape count "+id)
				inspect_model(body,row)
				sectors[zone.id]=sectors.get(zone.id,0)+1
			if body:
				body.free()
	for zone in BASELINE:
		if sectors.get(zone,0)!=BASELINE[zone]:
			bad("Changed Iron placement count in "+zone)
	if models.size()!=83:
		bad("Expected exactly 83 Iron components")
	for path in models:
		var rec:Dictionary=models[path]
		print("MODEL ",path.get_file().get_basename()," x",rec.uses," nodes ",rec.nodes,
			" surfaces ",rec.surfaces," albedo ",rec.mapped," normal ",rec.normal,
			" with_lod ",rec.lod," tris ",rec.tris," lowest ",rec.far)
	print("Placements ",seen.size()," sectors ",sectors," models ",models.size()," repeats ",reused)
	var normal_materials:=materials.keys().filter(func(m): return m.normal_enabled).size()
	print("Mesh resources ",meshes.size()," materials ",materials.size()," normal maps ",normal_maps.size()," normal materials ",normal_materials)
	print("Models with LODs ",models_with_lods," with normals ",models_with_normals," placements with normals ",normal_placements)
	print("Textures ",textures.size()," sizes ",sizes," max ",largest," decoded bytes incl. mipmaps ",decoded_bytes)
	for code in opaque_blends:
		print("Review opaque image on blend material ",code," x",models["res://assets/archive/"+code+".glb"].uses)
	print("One instance per model ",unique)
	print("All placements ",total)
	print("Audit ", "PASS" if failures==0 else "FAIL", " issues ",failures)
	quit(0 if failures==0 else 1)
