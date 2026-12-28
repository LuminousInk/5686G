class_name Rings
extends RefCounted

# Flat rings of light: where a leap comes down, and the edge of a stamp's shockwave.
static func make(tint: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = .93
	mesh.outer_radius = 1.0
	mesh.rings = 40
	mesh.ring_segments = 4
	mesh.material = Viewmodel.light_paint(tint,2.2,.75)
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
