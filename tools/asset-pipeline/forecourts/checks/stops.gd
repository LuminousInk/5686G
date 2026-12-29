extends RefCounted

# Each route runs under normal player movement between these points. Only the
# start is placed. Coordinates are relative to the parent sector, not the prop.
const DATA := {
	"seed":{
		"sector":"wattz", "root":"BlacklandSeed", "count":52,
		"path":[[37,112],[48,109],[59,104],[63,97],[68,97],[72,97],
			[80,97],[80,102],[74,102],[80,102],[80,107],[72,107],[64,107],[58,107]],
		"lanes":[[56,108,62,104],[61,95,61,110]]},
	"drumlin":{
		"sector":"capitol", "root":"DrumlinCounter", "count":20,
		"path":[[34,23],[24,23],[17,19],[15,0],[15,-25],[16,-48],[16,-64],
			[-10,-64],[-14,-64],[-16,-64],[-18.32,-64],[-20.1,-64],
			[-21.92,-64],[-19,-64],[-16,-64],[-12,-64],[-12,-58],
			[-17,-58],[-12,-58],[-11,-46],[-20,-46],[-22,-41],[-22,-18],[-22,10]],
		"lanes":[[-10,-77,-10,-43],[-11,-77,-11,-43]]},
	"relay":{
		"sector":"wattz", "root":"RelayHill", "count":24,
		"path":[[-70,-43],[-69,-36],[-61,-33],[-56,-33],[-56,-27],[-56,-22],
			[-53,-21],[-52,-18],[-52,-16],[-52,-18],[-53,-21],[-56,-22],
			[-56,-27],[-56,-33],[-46,-38]],
		"lanes":[[-70,-41,-67,-35],[-66,-33,-49,-33],[-49,-33,-45,-37]]}
}


# Compare skirt and frame supports with actual Jolt ray hits, independently of
# the model's own feet. The counter floor projects beyond its two long feet.
static func bearing(site, role: String) -> bool:
	if role not in ["eats","glasshouse","rv"]:
		return true
	var physics := site.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	var tests: Array
	match role:
		"eats":
			tests = [Vector3(-3.31,.66,-2.23)]
			for x in [-1.35,1.04,3.66]:
				for z in [-5.21,-2.06,1.98,5.18]:
					tests.append(Vector3(x,.66,z))
		"glasshouse":
			for x in [-7.56,7.56]:
				for z in [-10.,-3.36,3.36,10.]:
					tests.append(Vector3(x,0,z))
		"rv":
			for x in [-7.,-4.]:
				for z in [-2.96,3.16]:
					tests.append(Vector3(x,0,z))
	for target: Vector3 in tests:
		var p: Vector3 = site.to_global(target)
		var query := PhysicsRayQueryParameters3D.create(p+Vector3.UP*.07,p-Vector3.UP*.084)
		var hit := physics.intersect_ray(query)
		if hit.is_empty() or hit.collider!=site.support or absf(p.y-hit.position.y)>.021:
			print("BAD BEARING ",role," ",target)
			return false
	print("BEARING ",role," ",tests.size())
	return true


# Godot 4.6 can enable a depth pre-pass for blended glTF surfaces.
static func matches_alpha(spec: Dictionary, index: int, mat: BaseMaterial3D) -> bool:
	# Earlier receipts in the original two locations predate the mode column.
	if not spec.has("alpha_modes"):
		return mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED
	if index>=spec.alpha_modes.size():
		return false
	match spec.alpha_modes[index]:
		"MASK": return mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		"BLEND": return mat.transparency in [
			BaseMaterial3D.TRANSPARENCY_ALPHA,BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]
		"OPAQUE": return mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED
	return false


# Read only the staged GLB header and JSON. These archive meshes have
# albedo and normal maps, plus a few intentionally untextured surfaces.
static func materials(key: String, spec: Dictionary, mesh: Mesh) -> bool:
	if mesh.get_surface_count()!=spec.surfaces:
		return false
	var glb := FileAccess.open("res://archive/forecourts/"+key+".glb",FileAccess.READ)
	if not glb or glb.get_32()!=0x46546c67 or glb.get_32()!=2:
		return false
	glb.seek(12)
	var length := glb.get_32()
	if glb.get_32()!=0x4e4f534a or length>glb.get_length()-20:
		return false
	var doc = JSON.parse_string(glb.get_buffer(length).get_string_from_utf8())
	if not doc is Dictionary or doc.meshes[0].primitives.size()!=mesh.get_surface_count():
		return false
	var biggest := 0
	for s in mesh.get_surface_count():
		var mat := mesh.surface_get_material(s) as BaseMaterial3D
		if not mat or not matches_alpha(spec,s,mat):
			return false
		var surface: Dictionary = doc.materials[int(doc.meshes[0].primitives[s].material)]
		var color: Dictionary = surface.get("pbrMetallicRoughness",{})
		if color.has("baseColorTexture")!=(mat.albedo_texture!=null):
			return false
		if surface.has("normalTexture")!=(mat.normal_texture!=null and mat.normal_enabled):
			return false
		for tex: Texture2D in [mat.albedo_texture,mat.normal_texture,mat.roughness_texture,
				mat.metallic_texture,mat.ao_texture,mat.emission_texture]:
			if tex:
				biggest = maxi(biggest,maxi(tex.get_width(),tex.get_height()))
	return biggest==spec.texture_edge and biggest<=2048


static func views(stop: String) -> Array:
	match stop:
		"seed":
			return [
				["seed-wide",Vector3(54,-10.3,113),Vector3(78,-15.2,102),54],
				["seed-door",Vector3(62,-15.5,98),Vector3(72,-15.27,101),66],
				["seed-rows",Vector3(71.25,-15.27,97),Vector3(80,-15.8,103),73],
				["seed-glass",Vector3(80,-15.27,102),Vector3(74,-15.59,105.2),74]
			]
		"drumlin":
			return [
				["drumlin-wide",Vector3(-6,1.32,-75),Vector3(-21,-3.5,-64),58],
				["drumlin-patio",Vector3(-14,-5.37,-57.31),Vector3(-23,-5.93,-58.1),66],
				["drumlin-counter",Vector3(-18.45,-4.51,-64),Vector3(-22,-4.95,-64),76],
				["drumlin-pie",Vector3(-20,-4.51,-65.5),Vector3(-19,-5.02,-67),72]
			]
		"relay":
			return [
				["relay-wide",Vector3(-72,13.91,-47),Vector3(-55,10.6,-23),60],
				["relay-turn",Vector3(-58,8.19,-34),Vector3(-54,8.37,-25),69],
				["relay-log",Vector3(-54.6,8.675,-27.36),Vector3(-53,7.99,-24.83),70],
				["relay-camp",Vector3(-60,9.15,-11),Vector3(-51,7.82,-18),68]
			]
	return []


# The placement ledger is local to the review directory. Report transforms
# back from the published MultiMeshes, including each parent site rotation.
static func ledger(site: Node3D, key: String, data: Dictionary) -> bool:
	var folder := OS.get_environment("FORECOURT_AUDIT")
	if folder.is_empty():
		return true
	var path := folder.path_join(key+".csv")
	var out := FileAccess.open(path,FileAccess.WRITE)
	if out==null:
		push_error("Cannot open "+path)
		return false
	out.store_csv_line(["site","role","instance","archive_id","provider_id","source_node",
		"world_x","world_y","world_z","yaw_degrees","triangles","tier","sha256"])
	var total := 0
	for role in site.placements:
		var batch := site.get_node(role) as MultiMeshInstance3D
		var spec: Dictionary = data[role]
		for index in batch.multimesh.instance_count:
			var t := batch.global_transform*batch.multimesh.get_instance_transform(index)
			var axis := t.basis.z
			var p := t.origin
			out.store_csv_line([key,role,str(index),spec.ls_tag,spec.provider_id,str(int(spec.s[1])),
				"%.5f"%p.x,"%.5f"%p.y,"%.5f"%p.z,"%.4f"%rad_to_deg(atan2(axis.x,axis.z)),
				str(int(spec.triangles)),spec.tier,spec.sha256])
			total += 1
	out.flush()
	var ok := out.get_error()==OK
	out.close()
	print("LEDGER ",key," records=",total," ok=",ok)
	return ok
