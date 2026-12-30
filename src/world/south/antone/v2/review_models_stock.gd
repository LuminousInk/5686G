extends RefCounted

# Distinct Lavaca V2 review Models source; copied exact role-native loader.
# Historical pack remains untouched; ordinary dispatch cannot activate this loader.
const Collection = preload("res://world/south/collection.gd")
const CONTRACT := "res://world/south/antone/v2/review_models_exact_roles.json"
const PACK_BYTES := 275690088
const DIGEST := "ab3a872f5a0f2a76b5bc8f4e4ad9f57f5df292cb61c3e71565eb8bc0afc8e26d"
static var checked := false
static var loaded := false
static var stock := {}
static var allowed_roles := {}
var batches := {}


static func mount() -> bool:
	if OS.get_environment("LONESTAR_SOUTH_LAVACA_V2_REVIEW")!="1":
		return false
	if checked:
		return loaded
	checked=true
	# Separate V2 review only, no historical or partial review namespace.
	if OS.get_environment("LONESTAR_SOUTH_REVIEW_PEOPLE_SIX")=="1" or OS.get_environment("LONESTAR_SOUTH_REVIEW_FREIGHT_HARDWARE_RAILHEAD")=="1" or OS.get_environment("LONESTAR_SOUTH_ORIGINAL_V1_MODELS_REVIEW")=="1" or OS.get_environment("LONESTAR_SOUTH_REVIEW_BLACKLAND_DISPATCH")=="1":
		return false
	var folder:=OS.get_environment("LONESTAR_MODELS")
	if folder.is_empty() or not folder.is_absolute_path() or FileAccess.file_exists(folder.path_join("LoneStarModels.pck")):
		return false
	for row: Array in [
		["LoneStarCities.pck",202917652,"a7b3ae753eb64253d8e02fe5ee49a51a73f9cc46375a077d14fedfe6e9c0f065"],
		["LoneStarPeople.pck",60085884,"5a858d5432396a8aeede5e36418591047cc34ecc841dc82768a7f9f3bb2e725d"],
		["LoneStarSanAntonio-v2-verified.zip",248846949,"ed306468956c8ba369f960d1ad5e200b2afc548080406647fabccaa83884d9ee"]]:
		var required:=folder.path_join(row[0])
		if not FileAccess.file_exists(required):
			return false
		var source:=FileAccess.open(required,FileAccess.READ)
		if source==null or source.get_length()!=row[1] or FileAccess.get_sha256(required)!=row[2]:
			return false
	var path:=OS.get_environment("LONESTAR_SOUTH_LAVACA_V2_MODELS_PCK")
	if path.is_empty() or not path.is_absolute_path() or not FileAccess.file_exists(path):
		return false
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()!=PACK_BYTES or FileAccess.get_sha256(path)!=DIGEST:
		return false
	var contract=JSON.parse_string(FileAccess.get_file_as_string(CONTRACT))
	if not contract is Dictionary or contract.version!=1 or contract.pack_sha256!=DIGEST or contract.members.size()!=542 or contract.uids.size()!=271 or contract.roles.size()!=30:
		return false
	for member: String in contract.members:
		if FileAccess.file_exists(member) or ResourceLoader.exists(member):
			return false
	for token: String in contract.uids:
		var id:=ResourceUID.text_to_id(token)
		if id==ResourceUID.INVALID_ID or ResourceUID.has_id(id):
			return false
	if not ProjectSettings.load_resource_pack(path,false):
		return false
	for token: String in contract.uids:
		var id:=ResourceUID.text_to_id(token)
		var target: String=contract.uids[token]
		if not ResourceLoader.exists(target):
			return false
		if ResourceUID.has_id(id):
			if ResourceUID.get_id_path(id)!=target:
				return false
		else:
			ResourceUID.add_id(id,target)
	allowed_roles = contract.roles
	loaded = true
	return true


static func read(key: String) -> Dictionary:
	if not mount() or not allowed_roles.has(key) or not Collection.PIECES.has(key):
		return {}
	if stock.has(key):
		return stock[key]
	var row: Array = Collection.PIECES[key]
	var path := "res://"+String(row[0])+".glb"
	var record: Dictionary = allowed_roles[key]
	if record.path!=path or record.original_uid!=row[1]:
		return {}
	var scene := ResourceLoader.load(path,"PackedScene") as PackedScene
	if not scene:
		return {}
	var local := scene.instantiate()
	var nodes := local.find_children("*","MeshInstance3D",true,false)
	if local is MeshInstance3D:
		nodes.append(local)
	var pieces := []
	var names: Array[String] = []
	var triangles := 0
	var bounds := AABB()
	for node: MeshInstance3D in nodes:
		if not node.mesh or (row.size()>2 and String(node.name) not in row[2]):
			continue
		var pose := node.transform
		var parent := node.get_parent()
		while parent is Node3D:
			pose = parent.transform*pose
			parent = parent.get_parent()
		var box := pose*node.get_aabb()
		bounds = box if pieces.is_empty() else bounds.merge(box)
		pieces.append([node.mesh,pose])
		names.append(String(node.name))
		triangles+=int(node.mesh.get_faces().size()/3)
	local.free()
	var expected_names: Array = record.mesh_names.duplicate()
	expected_names.sort()
	names.sort()
	if pieces.is_empty() or bounds.size.length()<.0001 or names!=expected_names or triangles!=record.triangles:
		return {}
	var foot := bounds.get_center()
	foot.y = bounds.position.y
	for piece: Array in pieces:
		piece[1].origin -= foot
	stock[key] = {"parts":pieces,"size":bounds.size,"uid":row[1],"path":path}
	return stock[key]


# Longest dimension in metres. Keep the original scale ratios, UVs, tangents,
# normals, automatic importer LODs and shared mesh resources. Y is the support.
func place(key: String, role: String, foot: Vector3, length: float, yaw: float, reach := 110., normal := Vector3.UP) -> Vector3:
	var data := read(key)
	if data.is_empty():
		return Vector3.ZERO
	var size: Vector3 = data.size
	var scale := length/size[size.max_axis_index()]
	var basis := Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,deg_to_rad(yaw)).scaled(Vector3.ONE*scale)
	if not batches.has(key):
		batches[key] = {"poses":[],"roles":[],"reach":reach}
	batches[key].poses.append(Transform3D(basis,foot))
	batches[key].roles.append(role)
	batches[key].reach = maxf(reach,batches[key].reach)
	return size*scale


func publish(parent: Node3D) -> void:
	for key: String in batches:
		var data: Dictionary = stock[key]
		var batch: Dictionary = batches[key]
		var group := Node3D.new()
		group.name = "Source_"+key
		group.set_meta("source_uid",data.uid)
		group.set_meta("roles",batch.roles)
		group.set_meta("placements",batch.poses)
		group.set_meta("resolved_path",data.path)
		parent.add_child(group)
		for piece: Array in data.parts:
			var instance: GeometryInstance3D
			if batch.poses.size()==1:
				var single := MeshInstance3D.new()
				single.mesh = piece[0]
				single.transform = batch.poses[0]*piece[1]
				instance = single
			else:
				var multi := MultiMesh.new()
				multi.transform_format = MultiMesh.TRANSFORM_3D
				multi.mesh = piece[0]
				multi.instance_count = batch.poses.size()
				for i in batch.poses.size():
					multi.set_instance_transform(i,batch.poses[i]*piece[1])
				var repeated := MultiMeshInstance3D.new()
				repeated.multimesh = multi
				instance = repeated
			instance.layers |= Visuals.BOUNCED
			instance.visibility_range_end = batch.reach
			instance.visibility_range_end_margin = batch.reach*.1
			group.add_child(instance)
	batches.clear()
