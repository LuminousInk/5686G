class_name BuildState
extends Node

# Follows the condition of one plot building, and stages the work while it goes up.
static var haze: StandardMaterial3D


static func watch(body: StaticBody3D) -> void:
	var node := BuildState.new()
	node.name = "State"
	body.add_child(node)


func _enter_tree() -> void:
	var plots := get_parent().get_parent()
	if plots and plots.has_method("condition"):
		for change in ["struck","mended"]:
			if plots.has_signal(change) and not plots.is_connected(change,hit):
				plots.connect(change,hit)
		look.call_deferred()


func hit(index: int) -> void:
	if index==int(get_parent().get_meta("plot",-1)):
		look()


func look() -> void:
	if is_inside_tree():
		wear(get_parent(),get_parent().get_parent().call("condition",int(get_parent().get_meta("plot",0))))


static func wear(body: StaticBody3D, condition: float) -> void:
	var harm := clampf(1.0-condition,0,1)
	var top := AABB()
	for part in body.get_children():
		if part is MeshInstance3D and part.has_meta("tier"):
			part.set_instance_shader_parameter("harm",harm)
			top = top.merge(part.get_aabb())
	var smoke := body.get_node_or_null("Smoke") as CPUParticles3D
	if condition>=.45:
		if smoke:
			smoke.queue_free()
		return
	if not smoke:
		smoke = plume()
		body.add_child(smoke)
	smoke.position = Vector3(top.get_center().x*.5-1,top.size.y*.55,-1)
	smoke.scale_amount_max = lerpf(2.6,1.4,condition/.45)
	smoke.emitting = true


static func plume() -> CPUParticles3D:
	if not haze:
		haze = StandardMaterial3D.new()
		var round_ := GradientTexture2D.new()
		round_.fill = GradientTexture2D.FILL_RADIAL
		round_.fill_from = Vector2(.5,.5)
		round_.fill_to = Vector2(1,.5)
		round_.gradient = Gradient.new()
		round_.gradient.colors = PackedColorArray([Color(1,1,1,.55),Color(1,1,1,.22),Color(1,1,1,0)])
		round_.gradient.offsets = PackedFloat32Array([0,.5,1])
		round_.width = 64
		round_.height = 64
		haze.albedo_texture = round_
		haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		haze.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		haze.billboard_keep_scale = true
		haze.vertex_color_use_as_albedo = true
		haze.roughness = 1
	var smoke := CPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.amount = 14
	smoke.lifetime = 4.5
	smoke.preprocess = 3
	smoke.direction = Vector3(.25,1,.1)
	smoke.spread = 9
	smoke.gravity = Vector3(.15,.2,0)
	smoke.initial_velocity_min = .9
	smoke.initial_velocity_max = 1.4
	smoke.scale_amount_min = 1
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	smoke.emission_box_extents = Vector3(.7,.1,.5)
	var swell := Curve.new()
	swell.add_point(Vector2(0,.3))
	swell.add_point(Vector2(1,1))
	smoke.scale_amount_curve = swell
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(.10,.09,.08,0),Color(.12,.11,.10,.8),Color(.3,.28,.26,0)])
	fade.offsets = PackedFloat32Array([0,.15,1])
	smoke.color_ramp = fade
	var puff := QuadMesh.new()
	puff.material = haze
	smoke.mesh = puff
	smoke.visibility_range_end = 90
	return smoke


static func going_up(body: StaticBody3D, news: Array, time: float) -> void:
	var box := AABB()
	for part in news:
		if part is MeshInstance3D:
			box = part.get_aabb() if not box.has_volume() else box.merge(part.get_aabb())
	if not box.has_volume():
		return
	var poles := MeshInstance3D.new()
	poles.name = "Scaffold"
	poles.mesh = scaffold(box)
	poles.layers |= Visuals.BOUNCED
	body.add_child(poles)
	var strike := poles.create_tween()
	strike.tween_method(func(high): poles.set_instance_shader_parameter("grown",high),0.0,box.end.y+1.5,time*.25)
	strike.tween_interval(time*.95)
	strike.tween_method(func(high): poles.set_instance_shader_parameter("grown",high),box.end.y+1.5,0.0,time*.3)
	strike.tween_callback(poles.queue_free)
	for part in news:
		if not part is MeshInstance3D:
			continue
		var low: float = part.get_aabb().position.y
		var high: float = part.get_aabb().end.y+.05
		var begin := time*(.2+.8*clampf(low/box.end.y,0,1))
		var end := time*(.2+.8*clampf(high/box.end.y,0,1))
		part.set_instance_shader_parameter("grown",low-.1)
		part.hide()
		var climb: Tween = part.create_tween()
		climb.tween_interval(begin)
		climb.tween_callback(part.show)
		climb.tween_method(func(at): part.set_instance_shader_parameter("grown",at),low-.1,high,maxf(.2,end-begin))
		climb.tween_callback(func(): part.set_instance_shader_parameter("grown",1000.0))


# Poles lashed at every lift, boards to stand on, one ladder.
static func scaffold(box: AABB) -> ArrayMesh:
	var k := BuildWorks.new({"main":"#6b4a2c","trim":"#8a8f92"},"scaffold",1)
	var tall := maxf(2.4,box.end.y+.7)
	var a := box.position-Vector3(.25,0,.25)
	var b := box.end+Vector3(.25,0,.25)
	var bays := maxi(2,roundi((b.x-a.x)/2.3))
	var lifts := maxi(1,floori(tall/2.0))
	for z: float in [a.z,b.z]:
		for i in bays+1:
			var x := lerpf(a.x,b.x,float(i)/bays)
			k.rod("steel",x,0,z,.03,tall-k.roll(0,.5),-1,5)
		for n in lifts:
			var y := (n+1)*tall/(lifts+1)
			k.tube("steel",Vector3(a.x-.2,y,z),Vector3(b.x+.2,y,z),.028,-1,5,false)
			if z==b.z:
				for i in bays:
					k.box("grey",lerpf(a.x,b.x,(i+.5)/bays),y+.03,z-.2,(b.x-a.x)/bays+.1,.04,.42,0,0,k.roll(-1,1))
		k.beam("steel",Vector3(a.x,.1,z),Vector3(lerpf(a.x,b.x,1.0/bays),tall*.8,z),.04)
	k.ladder(a.x+.6,0,b.z+.1,tall*.75,0,"wood")
	var data: Dictionary = k.meshes("",{})
	var whole := ArrayMesh.new()
	for spot in data:
		for i in data[spot].get_surface_count():
			whole.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data[spot].surface_get_arrays(i),[],{},BuildSite.CORNERS)
			whole.surface_set_material(whole.get_surface_count()-1,data[spot].surface_get_material(i))
	return whole
