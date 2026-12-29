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


# Replace only the ten specific pending tree boxes. Never intercept the
# spring, a quest actor, or any already-resolved archive placement.
func adopt(sector: Node3D, grove: Stand, crowns, sources: Array[ArrayMesh]) -> void:
	stand = grove
	for key: String in stand.anchors:
		var id: int = stand.anchors[key]
		var tree := sector.get_node_or_null(NodePath(key)) as StaticBody3D
		if not tree or not tree.get_meta("placeholder_pending",false):
			crowns.hidden[id] = true
			continue
		if tree.get_meta("instance_id","")!="eden_"+key or tree.position.distance_to(stand.poses[id].origin)>2.5:
			crowns.hidden[id] = true
			continue
		var root := tree.get_node_or_null("VisualRoot")
		var collision := tree.find_children("*","CollisionShape3D",false,false)
		if not root or root.get_child_count()!=1 or collision.size()!=1:
			crowns.hidden[id] = true
			continue
		var original := root.get_child(0) as MeshInstance3D
		if not original or not original.mesh is BoxMesh:
			crowns.hidden[id] = true
			continue
		var hit := collision[0] as CollisionShape3D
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
			var body := StaticBody3D.new()
			body.name = "Roots_%d_%d" % [key.x,key.y]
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
			contact[key] = body
			parent.add_child(body)
