extends RefCounted

# Jolt builds the acceleration structure on first attachment, even for a
# shared Shape3D. Register at most one new strip of source triangles in one
# unit of work. Keep the whole page masked until its last strip is present.
const TRIANGLES := 768
const STRIDE := 3*TRIANGLES
var triangles: PackedVector3Array
var bodies: Array[StaticBody3D] = []
var sources: Array[Node3D] = []
var cursor := 0
var owners := []


func take() -> ConcavePolygonShape3D:
	var end := mini(triangles.size(),cursor+STRIDE)
	var part := ConcavePolygonShape3D.new()
	part.backface_collision = true
	part.set_faces(triangles.slice(cursor,end))
	cursor = end
	return part


func attach(body: StaticBody3D,parent: Node3D) -> void:
	body.visible = false
	body.collision_layer = 0
	body.collision_mask = 0
	parent.add_child(body)
	owners.append(body.get_shape_owners())
	bodies.append(body)


func advance() -> bool:
	if cursor<triangles.size():
		var strip := take()
		for i in bodies.size():
			# Keep exactly one shape owner and one instance transform per
			# placement. The strip is shared by every pose of this model.
			for owner: int in owners[i]:
				bodies[i].shape_owner_add_shape(owner,strip)
		if cursor<triangles.size():
			return false
	for body: StaticBody3D in bodies:
		body.collision_layer = 1
		body.collision_mask = 1
		body.visible = true
	for source: Node3D in sources:
		source.visible = true
	return true
