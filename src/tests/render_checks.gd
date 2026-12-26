extends RefCounted

const SHOTS = preload("res://rendering/bookmarks.gd").SHOTS


static func run(zone: Node, check: Callable) -> void:
	var rig = zone.lighting
	check_yard(zone,check)
	var env: Environment = rig.env
	check.call(zone.find_children("*", "DirectionalLight3D", true, false).size() == 1
		and rig.sun.shadow_enabled and rig.sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		and rig.sun.rotation_degrees.x > -35 and rig.sun.rotation_degrees.x < -10, "single low four-cascade sun")
	check.call(env.sky.sky_material is PhysicalSkyMaterial and rig.exposure.auto_exposure_enabled
		and env.tonemap_mode == Environment.TONE_MAPPER_AGX and env.glow_enabled, "physical sky and exposure")
	check.call(rig.exposure.auto_exposure_min_exposure_value == 2.0 and rig.exposure.auto_exposure_max_exposure_value == 4.5, "bounded eye adaptation")
	check.call(env.ssr_enabled and env.ssao_enabled and ProjectSettings.get_setting(
		"rendering/environment/screen_space_reflection/half_size"), "half-size SSR and ambient occlusion")
	check.call(env.volumetric_fog_enabled and zone.find_children("*","FogVolume",true,false).size() >= 2,
		"localized dust")
	for part in ["DepotYard","RoundhouseBays","Rails","Roof","TurntableOil","Locomotive6","Shed9"]:
		var mesh: Mesh = zone.get_node(part + "/Mesh").mesh
		check.call(valid_uv2(mesh), part + " UV2")
	check.call(rig.finishes.has("Brick") and rig.finishes.has("Wet"), "brick and wet floor finishes")
	var engine: Mesh = zone.get_node("Locomotive6/Mesh").mesh
	var bounds := engine.get_aabb()
	check.call(is_equal_approx(bounds.size.x, 14.7) and absf(bounds.position.y - 0.155) < 0.025,
		"14.7 m locomotive rests on rails")
	var textured := engine.get_surface_count() == 3
	for surface in engine.get_surface_count():
		var material := engine.surface_get_material(surface) as StandardMaterial3D
		textured = textured and material != null and material.albedo_texture != null and material.normal_texture != null and material.roughness_texture != null
	check.call(textured, "Steam Loco body, running gear and grille materials")
	var oil: StandardMaterial3D = zone.get_node("TurntableOil/Mesh").get_active_material(0)
	check.call(oil.roughness < 0.2 and oil.metallic > 0.2, "reflective oil")
	rig.toggle_headlamp()
	check.call(rig.headlamp.visible and rig.headlamp.get_parent() == zone.get_node("Player/Eyes"), "camera lamp")
	rig.cycle()
	check.call(env.sdfgi_enabled and rig.sun.light_cull_mask == 0 and not rig.headlamp.visible, "bounce isolation")
	rig.cycle()
	check.call(not env.sdfgi_enabled and rig.sun.visible and not rig.lamp.visible, "direct sun isolation")
	rig.cycle()
	check.call(zone.get_node("TurntableOil/Mesh").get_active_material(0) is ShaderMaterial, "inspection shader")
	rig.cycle()
	check.call(rig.mode == 0 and rig.headlamp.visible and env.sdfgi_enabled and
		zone.get_node("TurntableOil/Mesh").get_active_material(0) == oil, "hybrid restored")
	rig.toggle_headlamp()
	var files := {}
	for shot in SHOTS:
		var pos: Vector3 = shot[1]
		check.call(is_equal_approx(pos.y, 1.65) and pos.distance_to(shot[2]) > 1
			and not files.has(shot[0]), shot[0])
		files[shot[0]] = true
	check.call(files.size() == 4, "four unique bookmarks")


static func valid_uv2(mesh: Mesh) -> bool:
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		if arrays[Mesh.ARRAY_TEX_UV2] == null:
			return false
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for p in uv:
			if not p.is_finite() or p.x <= 0 or p.y <= 0 or p.x >= 1 or p.y >= 1:
				return false
		for i in range(0, indices.size(), 3):
			var a := uv[indices[i]]
			if absf((uv[indices[i+1]]-a).cross(uv[indices[i+2]]-a)) < 1e-12:
				return false
	return mesh.get_surface_count() > 0


static func check_yard(zone: Node, check: Callable) -> void:
	for part in ["Sidings", "RollingStock", "Services", "Bluffs", "Rocks", "Yucca"]:
		check.call(valid_uv2(zone.get_node(part + "/Mesh").mesh), part + " UV2")
	for part in ["RoundhouseBays", "Roof", "Shed9", "Locomotive6", "BoilerValves"]:
		var visual := zone.get_node(part + "/Mesh") as MeshInstance3D
		var radius := INF
		for vertex in visual.mesh.get_faces():
			var world := visual.global_transform * vertex
			radius = minf(radius, Vector2(world.x, world.z).length())
		var clearance := 17.0 if part in ["RoundhouseBays","Roof"] else 7.8
		check.call(radius > clearance, part + " outside open turntable")
	var loco := zone.get_node("Locomotive6") as Node3D
	var bridge := zone.get_node("Rails") as Node3D
	check.call(bridge.position.is_zero_approx() and bridge.basis.x.dot(loco.position.normalized()) < -.999
		and bridge.basis.is_equal_approx(loco.basis), "turntable aligned with engine approach")
	var space := bridge.get_world_3d().direct_space_state
	for angle in [-39,-28,-17,-6,5,16,27,38,49]:
		var axis := Vector3.FORWARD.rotated(Vector3.UP,deg_to_rad(-angle))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			axis*18.0+Vector3.UP*3,axis*18.0+Vector3.UP*9))
		check.call(not hit.is_empty() and hit.position.y > 5, "open bay with lintel at %d degrees" % angle)
