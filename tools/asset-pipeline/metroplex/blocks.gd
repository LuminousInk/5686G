extends "res://archive/metroplex/site.gd"

# Occluders have no visibility range of their own. The shortest source
# range for the large meshes here is 430 m. Disable all masks before
# the first covered span can fade, including at the district outskirts.
var walls: Array[OccluderInstance3D] = []
var near := false


func _process(_delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	var range_limit := 196. if near else 181.
	var local := eye!=null and eye.global_position.distance_squared_to(global_position)<range_limit*range_limit
	if near!=local:
		near = local
		for wall in walls:
			wall.visible = near


func block_sight(cover: ArrayOccluder3D, poses: Array) -> void:
	for pose: Transform3D in poses:
		# Account for the offset of a pivot and the full local bounds.
		if pose.origin.length()>192.:
			continue
		var mask := OccluderInstance3D.new()
		mask.occluder = cover
		mask.transform = pose
		mask.visible = near
		add_child(mask)
		walls.append(mask)
