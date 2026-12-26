extends RefCounted


static func run(zone: Node, check: Callable) -> void:
	var rig = zone.lighting
	for prop in ["Ticket", "SupplyLocker", "SaveCot", "Step", "Shed9"]:
		var node := zone.get_node(prop + "/Mesh") as MeshInstance3D
		var footprint: AABB = node.global_transform * node.get_aabb()
		var closest := Vector2.ZERO.clamp(Vector2(footprint.position.x, footprint.position.z),Vector2(footprint.end.x, footprint.end.z))
		check.call(absf(footprint.position.y)<.02 and closest.length()>8.05,prop+" rests on level apron")
	var proxy := zone.get_node("LightProbeDummy") as Node3D
	var bounds := AABB(proxy.global_position, Vector3.ZERO)
	var bottom := INF
	var dynamic := true
	for limb in proxy.find_children("*","MeshInstance3D",true,false):
		var box: AABB = limb.global_transform * limb.get_aabb()
		bounds = bounds.merge(box)
		bottom = minf(bottom,box.position.y)
		var skin := limb.get_active_material(0) as ShaderMaterial
		dynamic = dynamic and skin.get_shader_parameter("dynamic_probe")
	check.call(absf(bottom) < .02 and absf(bounds.end.y-bottom-1.8)<.001, "1.80 m proxy at grade")
	check.call(dynamic and proxy.has_node("Pelvis/Spine/ShoulderL/ElbowL"), "articulated probe receiver")
	var probes: ImageTexture3D = rig.hybrid.probes
	check.call(probes.get_width()==15 and probes.get_height()==5 and probes.get_depth()==11, "825 probe volume")
	var atlas: Image = load("res://rendering/baked/Probes.exr").get_image()
	var glow := atlas.get_pixel(5,21)
	check.call(glow.r > glow.g and glow.g > glow.b and glow.b>0, "warm door probe")
	var covered := {}
	for shader in rig.hybrid.cache.values():
		if not shader.get_shader_parameter("dynamic_probe"):
			var map: Texture2D = shader.get_shader_parameter("irradiance")
			if map and map.get_width() >= 512:
				covered[map.resource_path] = true
	check.call(covered.size()==13 and rig.hybrid.oil.emission_on_uv2 and
		rig.hybrid.oil.emission_texture != null, "fourteen indirect maps bound")
	check.call(zone.has_node("BoilerValves/Collider") and
		preload("res://tests/render_checks.gd").valid_uv2(zone.get_node("BoilerValves/Mesh").mesh), "manifold UV2 and collision")
	var receiver: ShaderMaterial = zone.get_node("RoundhouseBays/Mesh").get_active_material(0)
	rig.cycle()
	check.call(receiver.get_shader_parameter("baked") and not rig.lamp.visible, "baked-only inspection")
	rig.cycle()
	check.call(not receiver.get_shader_parameter("baked") and not rig.hybrid.oil.emission_enabled, "direct mode bypasses maps")
	rig.cycle()
	rig.cycle()
	check.call(receiver.get_shader_parameter("baked") and rig.hybrid.oil.emission_enabled, "hybrid map restoration")
	for name in ["brick","cast","soil","iron","concrete"]:
		var tex: Texture2D = load("res://rendering/materials/"+name+"_orm.png")
		check.call(tex.get_width() <= 2048 and tex.get_height() <= 2048 and tex.get_image().has_mipmaps(), name+" mip chain")
