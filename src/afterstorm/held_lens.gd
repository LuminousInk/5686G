extends RefCounted


static func dress(root: Node3D, layer: int, lens: float) -> void:
	for mesh: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		mesh.layers = layer
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mesh.get_surface_override_material_count():
			var paint := mesh.get_active_material(i)
			if paint is BaseMaterial3D:
				paint = paint.duplicate()
				paint.use_z_clip_scale = true
				paint.z_clip_scale = .3
				paint.use_fov_override = true
				paint.fov_override = lens
				if mesh.material_override:
					mesh.material_override = paint
				else:
					mesh.set_surface_override_material(i,paint)
