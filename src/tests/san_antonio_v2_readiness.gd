extends RefCounted

# Read-only V2 audit shared by the native desk test and the private inventory.
# Never mount a pack, swap the kit or instantiate another city to check the first.
const Dispatch = preload("res://world/south/antone/dispatch.gd")
const Gate = Dispatch.ReviewGate
const Kit = Gate.ReviewKit
const Publisher = preload("res://world/south/antone/v2/publisher.gd")
const Counters = preload("res://world/south/antone/v2/counters.gd")
const Streets = preload("res://world/south/antone/v2/streets.gd")
const Pavements = preload("res://world/south/antone/v2/pavements.gd")
const Geometry = preload("res://tests/antone_collision.gd")
const STATIC_COUNT := 2551
const FITTING_COUNT := 143
var buildings := {}
var fittings := {}
var notes := {}
var cast := {}
var roles := {}
var book := {}
var relief
var lattice := {}


static func add(counts: Dictionary,block: String,key: String) -> void:
	var address := block+"/"+key
	counts[address] = counts.get(address,0)+1


# Count the real freeway and orchard generators without building scene nodes.
func grade(x: float,z: float) -> float:
	return relief.grade(x+relief.depot.x,z+relief.depot.z,lattice)


func place(block: String,key: String,_pose: Transform3D) -> void:
	add(buildings,block,key)


func street(block: String,row: Array) -> void:
	add(buildings,block,row[0])


func _init(profile) -> void:
	relief = profile
	Publisher.Downtown.Freeways.new().install(self)
	preload("res://world/south/antone/v2/rose.gd").plant(self)
	for districts: Dictionary in Publisher.Downtown.BLOCKS+[Streets.ROWS]:
		for block: String in districts:
			for row: Array in districts[block]:
				street(block,row)
	for block: String in Pavements.EDGES:
		for run: Array in Pavements.EDGES[block]:
			for key: String in run[3]:
				add(buildings,block,key)
	for block: String in Counters.FIXTURES:
		for row: Array in Counters.FIXTURES[block]:
			add(fittings,block,row[0])
			roles[row[0]] = true
			if row.size()>6:
				notes[block+"/"+row[0]] = Counters.NOTES[row[6]]
	for block: String in Publisher.Neighbours.POSTS:
		for row: Array in Publisher.Neighbours.POSTS[block]:
			var parcel: String = row[8] if row.size()>8 else ""
			cast[row[0]] = [block,row[1],parcel]
			if not parcel.is_empty():
				roles[parcel] = true


static func total(counts: Dictionary) -> int:
	return counts.values().reduce(func(sum,n): return sum+n,0)


static func mounted_uid(token: String,path: String) -> bool:
	var id := ResourceUID.text_to_id(token)
	return ResourceUID.has_id(id) and ResourceUID.get_id_path(id)==path and ResourceLoader.exists(path)


func source_roles(contract: Dictionary) -> bool:
	if contract.get("pack_sha256")!=Kit.DIGEST or contract.get("bytes")!=Kit.PACK_BYTES:
		return false
	if not contract.get("roles") is Dictionary or not contract.get("uids") is Dictionary or not contract.get("members") is Array:
		return false
	var paths := {}
	for key: String in roles:
		var row: Array = Kit.Collection.PIECES.get(key,[])
		var record: Dictionary = contract.roles.get(key,{})
		if row.is_empty() or record.get("original_uid")!=row[1]:
			return false
		var path := "res://"+String(row[0])+".glb"
		if record.get("path")!=path or path not in contract.uids.values() or path+".import" not in contract.members:
			return false
		# E.g. radio, cup and chair share a GLB and original UID.
		if row.size()>2:
			var expected: Array = row[2].duplicate()
			var actual: Array = record.get("mesh_names",[]).duplicate()
			expected.sort()
			actual.sort()
			if expected!=actual:
				return false
		paths[path] = true
	return paths.size()==16 and roles.size()==24


func source_ready(mounted := false) -> bool:
	for path: String in Gate.SOURCE_PINS:
		if FileAccess.get_sha256("res://"+path)!=Gate.SOURCE_PINS[path]:
			printerr("HOLD Lavaca V2 changed source ",path)
			return false
	var contract = JSON.parse_string(FileAccess.get_file_as_string(Kit.CONTRACT))
	if not contract is Dictionary or not source_roles(contract):
		return false
	if mounted:
		if not Kit.loaded or Kit.allowed_roles!=contract.roles:
			return false
		for token: String in contract.uids:
			if not mounted_uid(token,contract.uids[token]):
				return false
	return total(buildings)==STATIC_COUNT and total(fittings)==FITTING_COUNT and notes.size()==15 and cast.size()==28


func same_groups(found: Dictionary,counters: Dictionary,messages: Dictionary,residents: Dictionary) -> bool:
	return found==buildings and counters==fittings and messages==notes and residents==cast


func read_book() -> bool:
	var path := Gate.checked_folder.path_join(Publisher.Depot.FILE)
	if Publisher.Depot.archive_path!=path or FileAccess.get_sha256(path)!=Publisher.Depot.DIGEST:
		return false
	var zip := ZIPReader.new()
	if zip.open(path)!=OK:
		return false
	var header = JSON.parse_string(zip.read_file("book.json").get_string_from_utf8())
	zip.close()
	if not header is Dictionary or not header.get("models") is Dictionary:
		return false
	book = header.models
	return book.size()==Dispatch.Gate.ARCHIVES[Dispatch.Gate.V2].models


func source_page(body: StaticBody3D) -> bool:
	var key: String = body.get_meta("module","")
	var uid: String = body.get_meta("source_uid","")
	var view := body.get_child(-1) as MultiMeshInstance3D
	if uid.is_empty() or not view or not view.multimesh or not view.multimesh.mesh:
		return false
	if not book.has(key):
		var city = Publisher.Downtown.City
		return not body.has_meta("part_of") and city.records.get(key,{}).get("uid")==uid \
			and city.meshes.get(key)==view.multimesh.mesh
	if book[key].source!=uid or book[key].node!=body.get_meta("source_node",-1):
		return false
	if body.has_meta("part_of"):
		var first := body.get_parent().get_node_or_null(body.get_meta("part_of"))
		if not first or first.get_meta("module","")!=key or not first.has_meta("placements"):
			return false
		var page_key := view.multimesh.mesh.resource_name
		return page_key!=key and String(body.name)==String(first.name)+page_key.trim_prefix(key) \
			and book[key].pages.any(func(page): return page.key==page_key)
	# One primary placement row may span multiple native render/collision pages.
	for page: Dictionary in book[key].pages:
		var name := String(body.name)+String(page.key).trim_prefix(key)
		var part := body.get_parent().get_node_or_null(name) as StaticBody3D
		if not part or part.get_meta("module","")!=key:
			return false
		var surface := part.get_child(-1) as MultiMeshInstance3D
		if not surface or not surface.multimesh or not surface.multimesh.mesh or surface.multimesh.mesh.resource_name!=page.key:
			return false
	return true


func resident_matches(node,who: String) -> bool:
	if not cast.has(who) or not node is Publisher.Neighbours.Resident or not node.animation:
		return false
	var row: Array = cast[who]
	var record: Dictionary = Publisher.Neighbours.records.get(row[1],{})
	if record.get("kind")!="person" or record.source!=node.get_meta("cast_archive",""):
		return false
	if node.get_shape_owners().size()!=1 or node.get_meta("cast_model","")!=row[1] or node.get_meta("block","")!=row[0]:
		return false
	if row[2].is_empty():
		return true
	var parcels: Array = node.find_children("Source_"+row[2],"Node3D",true,false)
	var stock: Dictionary = Kit.stock.get(row[2],{})
	if parcels.size()!=1 or stock.is_empty():
		return false
	var prop: Node3D = parcels[0]
	return prop.visible and prop.get_meta("roles",[])==["parcel"] and prop.get_meta("source_uid","")==stock.uid \
		and prop.get_meta("resolved_path","")==stock.path and prop.get_child_count()==stock.parts.size()


# Only accept the finished review publisher on the original River Walk sector.
func live(world) -> bool:
	var stream = world.sectors
	if not Dispatch.v2_review_source_receipt() or not Gate.passed or not source_ready(true):
		return false
	if world.relief.antone_generation!=Dispatch.Gate.V2_REVIEW or not stream.southern is Publisher:
		return false
	if stream.failed or stream.busy() or not stream.southern.finished or not stream.southern.wanted:
		return false
	if Gate.OriginalKit.loaded or not Kit.stock.has_all(roles.keys()):
		return false
	if not stream.loaded.has_all(["river_walk","mission"]) or not read_book():
		return false
	var river: Node3D = stream.loaded.river_walk
	var area := river.get_node_or_null("SanAntonio") as Marker3D
	if not area or area.has_meta("stream_builder") or not area.global_position.is_zero_approx():
		return false
	var found := {}
	var counters := {}
	var messages := {}
	var residents := {}
	for child in river.get_children():
		if child==area or not child is Marker3D:
			continue
		if child.has_meta("stream_builder") or String(child.name).begins_with("SanAntonio"):
			return false
		# Godot may automatically rename a duplicate to @Marker3D@N.
		for item in child.get_children():
			if item.has_meta("san_antonio_resident") or item.has_meta("placements") and item.has_meta("module"):
				return false
	for node in area.get_children():
		if node.has_meta("san_antonio_resident"):
			var who: String = node.get_meta("san_antonio_resident")
			if residents.has(who) or not resident_matches(node,who):
				return false
			residents[who] = cast[who]
		elif node is Marker3D:
			for source in node.get_children():
				if not source.has_meta("placements"):
					continue
				var key := String(source.name).trim_prefix("Source_")
				var address := String(node.name)+"/"+key
				if counters.has(address) or not fitting(source,key):
					return false
				counters[address] = source.get_meta("placements").size()
				var body := node.get_node(String(node.name)+"_"+key)
				if body.has_meta("san_antonio_note"):
					messages[address] = body.get_meta("san_antonio_note")
		elif node.has_meta("placements") or node.has_meta("part_of"):
			if not node is StaticBody3D or not source_page(node) or not Geometry.matches(node):
				return false
			# Split mesh pages share one set of placement rows.
			for item: Array in node.get_meta("placements",[]):
				add(found,item[1],node.get_meta("module"))
	return same_groups(found,counters,messages,residents)


# The legacy Geometry.fitting() reads historical Models. In review, inspect
# only the actual submeshes already resolved by the distinct V2 provider.
static func fitting(source: Node3D,key: String) -> bool:
	var district := source.get_parent()
	var body := district.get_node_or_null(String(district.name)+"_"+key) as StaticBody3D
	if not body or body.collision_layer!=1 or body.collision_mask!=1 or not source.visible or not body.visible:
		return false
	var data: Dictionary = Kit.stock.get(key,{})
	var record: Dictionary = Kit.allowed_roles.get(key,{})
	if data.is_empty() or record.is_empty() or data.uid!=record.original_uid or data.path!=record.path:
		return false
	if data.uid!=source.get_meta("source_uid","") or data.path!=source.get_meta("resolved_path",""):
		return false
	var poses: Array = source.get_meta("placements")
	var labels: Array = source.get_meta("roles",[])
	var owners := body.get_shape_owners()
	if poses.is_empty() or labels.count(String(district.name))!=poses.size() or labels.size()!=poses.size():
		return false
	if owners.size()!=poses.size() or source.get_child_count()!=data.parts.size():
		return false
	var faces := PackedVector3Array()
	for j in data.parts.size():
		var part: Array = data.parts[j]
		faces.append_array(part[1]*part[0].get_faces())
		var view := source.get_child(j) as GeometryInstance3D
		if not view or not view.visible:
			return false
		if poses.size()==1:
			if not view is MeshInstance3D or view.mesh!=part[0] or not view.transform.is_equal_approx(poses[0]*part[1]):
				return false
		else:
			if not view is MultiMeshInstance3D or not view.multimesh or view.multimesh.mesh!=part[0] or view.multimesh.instance_count!=poses.size():
				return false
			if DisplayServer.get_name()!="headless":
				for i in poses.size():
					if not view.multimesh.get_instance_transform(i).is_equal_approx(poses[i]*part[1]):
						return false
	if faces.size()!=3*record.triangles:
		return false
	var stride := preload("res://world/south/antone/surfaces.gd").STRIDE
	for i in owners.size():
		var id: int = owners[i]
		if body.is_shape_owner_disabled(id) or not body.shape_owner_get_transform(id).is_equal_approx(poses[i]):
			return false
		var count := body.shape_owner_get_shape_count(id)
		if count!=ceili(float(faces.size())/stride):
			return false
		for j in count:
			var shape := body.shape_owner_get_shape(id,j) as ConcavePolygonShape3D
			if not shape or not shape.backface_collision or shape.get_faces()!=faces.slice(j*stride,(j+1)*stride):
				return false
	return true
