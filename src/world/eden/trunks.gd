extends RefCounted

const Stand = preload("res://world/eden/stand.gd")
var stand: Stand
var contact := {}
var cache := {}
var swapped := 0


func shape(id: int) -> CylinderShape3D:
	var height := stand.sizes[id]
	var radius: float = stand.RADII[stand.kinds[id]]*height
	var key := Vector2i(roundi(radius*100.),roundi(maxf(2.1,height*.25)*10.))
	if not cache.has(key):
		var cylinder := CylinderShape3D.new()
		cylinder.radius = key.x*.01
		cylinder.height = key.y*.1
		cache[key] = cylinder
	return cache[key]


# A pending flag alone does not mean the original archive slot survived
# the asynchronous load. Leave another provider's visual and shape together.
func anchor_slot(sector: Node3D, key: String) -> StaticBody3D:
	var tree := sector.get_node_or_null(NodePath(key)) as StaticBody3D
	if not tree or tree.is_queued_for_deletion() or not tree.get_meta("placeholder_pending",false):
		return null
	if tree.get_meta("instance_id","")!="eden_"+key or tree.get_meta("sector_id","")!="eden":
		return null
	if tree.get_meta("asset_tag","")!="foliage.crimson_banyan" or tree.get_meta("resolved_path","")!="":
		return null
	if tree.position.distance_to(stand.poses[stand.anchors[key]].origin)>2.5:
		return null
	var root := tree.get_node_or_null("VisualRoot")
	var collision := tree.find_children("*","CollisionShape3D",false,false)
	if not root or root.get_child_count()!=1 or collision.size()!=1 or tree.get_shape_owners().size()!=1:
		return null
	var original := root.get_child(0) as MeshInstance3D
	var hit := collision[0] as CollisionShape3D
	if not original or not original.mesh is BoxMesh or hit.disabled or not hit.shape is BoxShape3D:
		return null
	return tree if hit.shape.size.is_equal_approx(original.mesh.size) else null


func adopt(sector: Node3D, grove: Stand, crowns, sources: Array[ArrayMesh]) -> void:
	stand = grove
	for key: String in stand.anchors:
		var id: int = stand.anchors[key]
		var tree := anchor_slot(sector,key)
		if not tree:
			crowns.hidden[id] = true
			continue
		var original := tree.get_node("VisualRoot").get_child(0)
		var hit := tree.find_children("*","CollisionShape3D",false,false)[0] as CollisionShape3D
		var stem := shape(id)
		hit.shape = stem
		hit.position = stand.poses[id].origin-tree.position+Vector3.UP*stem.height*.5
		var source := sources[stand.kinds[id]]
		original.free()
		tree.set_meta("placeholder_pending",false)
		tree.set_meta("resolved_path",source.resource_path)
		tree.set_meta("canopy_file",source.get_meta("source"))
		tree.set_meta("placement_id",stand.ids[id])
		tree.set_meta("canopy_index",id)
		swapped+=1


# Thin juvenile shoots bend out of the way. Solid trunks use one cylinder
# each, grouped by terrain block. Keep a full extra block beyond vehicle reach.
func update(parent: Node3D, eye: Vector3) -> void:
	var at := Vector2(eye.x,eye.z)
	for key: Vector2i in stand.blocks:
		var gap := at.distance_squared_to(stand.centre(key))
		if contact.has(key):
			if gap>139.*139.:
				contact[key].queue_free()
				contact.erase(key)
		elif gap<105.*105.:
			var body := build_block(key)
			contact[key] = body
			parent.add_child(body)


func build_block(key: Vector2i) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Roots_%d_%d" % [key.x,key.y]
	var indices := PackedInt32Array()
	for id: int in stand.blocks[key]:
		if stand.sizes[id]<2.7 and stand.sizes[id]*stand.RADII[stand.kinds[id]]<.085:
			continue
		if stand.ids[id].begins_with("sanctuary_"):
			continue
		var cylinder := shape(id)
		var origin := stand.poses[id].origin+Vector3.UP*cylinder.height*.5
		var slot := body.create_shape_owner(body)
		body.shape_owner_add_shape(slot,cylinder)
		body.shape_owner_set_transform(slot,Transform3D(Basis.IDENTITY,origin))
		# Blocks are immutable until unload. The shape index in a Jolt
		# hit resolves to the same stand index as a canopy instance.
		indices.append(id)
	body.set_meta("canopy_indices",indices)
	return body
