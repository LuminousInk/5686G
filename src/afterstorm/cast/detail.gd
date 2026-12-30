extends RefCounted

# Keep the importer’s full near-field error budget for faces, hands and sights.
# The same indexed surfaces and skin can use coarser edge lengths on the far
# side of the yard. Leave a smaller bias change when zoom sees that far.
var geometry := []
var last := 0


func fit(skin: Skeleton3D, camera: Camera3D, distance_squared: float) -> void:
	var depth := sqrt(distance_squared)*clampf(camera.fov/78.,.4,1.)
	var band := roundi(smoothstep(4.,13.,depth)*8.)
	if band==last:
		return
	last = band
	if geometry.is_empty():
		geometry = skin.find_children("*","MeshInstance3D",true,false)
	# Quantizing the bias avoids invalidating every instance every frame.
	for mesh in geometry:
		if is_instance_valid(mesh):
			mesh.lod_bias = 1.-band*.06
