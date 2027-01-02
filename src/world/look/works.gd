extends Node3D
# What the people of a place have built round it: barricades, lookouts, fires, flags. One small script per place says what goes where.
# Places are metres from the sector's own origin. Nothing that was there before moves.

# ---- what a place fills in
var origin := Vector3.ZERO
var level := Vector2.ZERO	# where the ground counts as the floor, for mud and splash
var pieces := {}	# piece: [x, z, turn in degrees, height over the ground, size]
var solid := {}	# what a body runs into: piece -> [size, middle]
var tall := []	# shows from down the road
var shady := []	# throws a shadow on phones too
var flat := []	# never throws one
var crisp := []	# keeps its full shape from further off: lettering
var daubs := []	# cell, x, height, z, turn, size, paint, tilt
var spills := []	# on the ground: cell, x, z, turn, size, paint
var wrecks := []	# truck, x, z, turn, height, lean, and whether it burns
var fires := []	# x, z, height, size, smoke, sparks
var glows := []	# light with no flame of its own: x, z, height, reach, strength
var smoke := []	# far columns: x, z, width, height
var rust := 1.
var streaks := 0.	# rain and smoke down tall concrete
var upkeep := 0.	# how well paint is looked after
var ruddy := 1.	# how bright fresh rust is
var stone := "plaster"	# the map its stones are cut from
var stone_metres := 1.11
var leans := []	# pieces that lie with the slope; "wreck" for the trucks
# ----
var phone := Picture.simple()
var scrap: ShaderMaterial
var wreck: ShaderMaterial
var meshes := {}
var flames: Array[OmniLight3D] = []
# A fire carries further once the sun is off it. looks.gd sets it with the hour.
static var dark := 0.
var was_dark := 0.
var clock := 0.


func build(relief: Callable, maps: Dictionary, packed: PackedScene, also: PackedScene = null) -> void:
	name = "Works"
	var host: Object = relief.get_object()
	covered = host!=null and "world" in host and host.world.sectors.budget.travel
	scrap = coat(maps)
	wreck = coat(maps)
	wreck.set_shader_parameter("wreck",true)
	wreck.set_shader_parameter("rust",rust)
	for mat in [scrap,wreck]:
		mat.set_shader_parameter("ruddy",ruddy)
		mat.set_shader_parameter("streaks",streaks)
		mat.set_shader_parameter("upkeep",upkeep)
	var ground := func(x: float, z: float) -> float: return relief.call(origin.x+x,origin.z+z)
	scrap.set_shader_parameter("floor_y",ground.call(level.x,level.y))
	wreck.set_shader_parameter("floor_y",ground.call(level.x,level.y))
	var kit: Node = packed.instantiate()
	if also!=null:
		kit.add_child(also.instantiate())
	for id: String in pieces:
		var rows: Array[Transform3D] = []
		for spot: Array in pieces[id]:
			var turned := Basis(Vector3.UP,deg_to_rad(spot[2])).scaled(Vector3.ONE*spot[4])
			rows.append(Transform3D(turned,Vector3(spot[0],ground.call(spot[0],spot[1])+spot[3],spot[1])))
			if id in leans:
				rows[-1].basis = slope(ground,spot[0],spot[1])*rows[-1].basis
		var source: MeshInstance3D = kit.find_child(id,true,false)
		lay(id,rows,source.mesh)
		if solid.has(id):
			for at in rows:
				block(at,solid[id][0],solid[id][1])
	kit.free()
	for spot: Array in wrecks:
		burnt(spot,ground)
	if not daubs.is_empty():
		paint(maps.daub,ground)
	for f: Array in fires:
		burn(Vector3(f[0],ground.call(f[0],f[1])+f[2],f[1]),f[3],f[4],f[5])
	for g: Array in glows:
		glow(Vector3(g[0],ground.call(g[0],g[1])+g[2],g[1]),g[3],g[4],g[5] if g.size()>5 else Color(1.,.55,.25))
	for spot: Array in smoke:
		plume(Vector3(spot[0],ground.call(spot[0],spot[1]),spot[1]),Vector2(spot[2],spot[3]),spot[4])


# How the ground tilts here, taken over the length of a car.
func slope(ground: Callable, x: float, z: float) -> Basis:
	var up := Vector3(ground.call(x-1.7,z)-ground.call(x+1.7,z),3.4,ground.call(x,z-1.7)-ground.call(x,z+1.7)).normalized()
	return Basis(Quaternion(Vector3.UP,up))


func coat(maps: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/look/scrap.gdshader")
	for pair in [["metal","iron_a"],["metal_n","iron_n"],["wood","timber_a"],["wood_n","timber_n"],["stone",stone+"_a"],["stone_n",stone+"_n"]]:
		mat.set_shader_parameter(pair[0],maps[pair[1]])
	mat.set_shader_parameter("stone_metres",stone_metres)
	mat.set_shader_parameter("grime",preload("res://world/look/maps/grime.png"))
	return mat


func lay(id: String, rows: Array[Transform3D], mesh: Mesh) -> void:
	# Pieces stand far apart, so each is its own node: it drops detail by its own distance.
	for at in rows:
		var node := MeshInstance3D.new()
		node.name = id
		node.mesh = mesh
		node.material_override = scrap
		node.transform = at
		node.lod_bias = 1. if id in ["colours","standard","sign"] or id in crisp or id.begins_with("tyre") else (.22 if phone else .6)
		node.visibility_range_end = (110. if phone else 150.) if id in tall else (50. if phone else 85.)
		if id in flat or phone and not id in shady:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node,true)


# A better figure in the place of one of the kit's people. The person is still who and where they were: only the picture changes.
# Separate actor preservation policy shares Originals' single provenance walk.
const Originals = preload("res://world/look/originals.gd")
static func preserve_model(node: Node) -> bool:
	return Originals.theirs(node,true)


func stand_in(id: String, packed: PackedScene, person: Node3D, turn := 0.) -> void:
	if preserve_model(person) or person.find_children("*","GeometryInstance3D",true,false).any(preserve_model):
		return
	later(func() -> void:
		if is_instance_valid(person):
			take_over(id,packed,person,turn))


func take_over(id: String, packed: PackedScene, person: Node3D, turn: float) -> void:
	if preserve_model(person) or person.find_children("*","GeometryInstance3D",true,false).any(preserve_model):
		return
	# The kit turns its people round inside the body, so face the way the old figure faced.
	var facing := person.global_basis
	for group: GeometryInstance3D in person.find_children("*","GeometryInstance3D",true,false):
		group.visible = false
		facing = group.global_basis
	var kit: Node = packed.instantiate()
	var source: MeshInstance3D = kit.find_child(id,true,false)
	# Close up, the figure is drawn whole, from a copy without the importer's coarser levels: those lose the face first.
	var whole := ArrayMesh.new()
	for i in source.mesh.get_surface_count():
		whole.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source.mesh.surface_get_arrays(i))
	var near := 11. if phone else 24.
	for far in [false,true]:
		var node := MeshInstance3D.new()
		node.name = id.capitalize()+("Far" if far else "")
		node.mesh = source.mesh if far else whole
		node.material_override = scrap
		node.lod_bias = 2.
		node.visibility_range_begin = near if far else 0.
		node.visibility_range_end = (70. if phone else 110.) if far else near
		add_child(node)
		node.global_transform = Transform3D(facing.orthonormalized()*Basis(Vector3.UP,deg_to_rad(turn)),person.global_position)
	kit.free()


# A modelled piece in the place of one of the kit's plain blocks, near to; the block itself still stands for it far off.
# A slot that holds a real model of its own is left alone.
func stand_for(id: String, packed: PackedScene, slot: Node3D, near: float, far := 0., turn := 0.) -> void:
	if preserve_model(slot) or slot.find_children("*","GeometryInstance3D",true,false).any(preserve_model) or not slot.get_meta("placeholder_pending",true):
		return
	for part: GeometryInstance3D in slot.find_children("*","GeometryInstance3D",true,false):
		part.visibility_range_begin = near
		part.visibility_range_begin_margin = 0.
	# Some blocks get their detail later, piece by piece (interiors/refinery.gd). That is for far off too.
	slot.get_node("VisualRoot").child_entered_tree.connect(func(part: Node) -> void:
		if is_instance_valid(slot) and part is GeometryInstance3D and not preserve_model(slot) and not preserve_model(part):
			part.visibility_range_begin = near)
	if not meshes.has(id):
		learn(packed)
	var node := MeshInstance3D.new()
	node.name = id
	node.mesh = meshes[id]
	node.material_override = scrap
	node.lod_bias = (.30 if phone else .8)*(4. if near>200. else 1.)
	node.visibility_range_end = near if far==0. else far
	if phone and not id in shady:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node,true)
	node.global_transform = slot.global_transform.orthonormalized()*Transform3D(Basis(Vector3.UP,deg_to_rad(turn)),Vector3.ZERO)


func learn(packed: PackedScene) -> void:
	var kit: Node = packed.instantiate()
	for source: MeshInstance3D in kit.find_children("*","MeshInstance3D",true,false):
		meshes[String(source.name)] = source.mesh
	kit.free()


func block(at: Transform3D, size: Vector3, middle: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = middle
	body.add_child(shape)
	body.transform = at.orthonormalized()
	body.name = "Solid"
	add_child(body,true)


# The game's own trucks, burnt out: one or two wheels gone, the rest sunk to the rims.
# What you bump into stands at once. The truck itself is read on a thread, unless a loading screen covers for it.
func burnt(spot: Array, ground: Callable) -> void:
	var at := Transform3D(Basis(Vector3.UP,deg_to_rad(spot[3]))*Basis.from_euler(spot[5]*PI/180.)*Basis.from_euler(Vector3(.035,0,-.05) if spot[6] else Vector3.ZERO),Vector3(spot[1],ground.call(spot[1],spot[2])+spot[4]-(.14 if spot[6] else 0.),spot[2]))
	if "wreck" in leans:
		at.basis = slope(ground,spot[1],spot[2])*at.basis
	block(at,Vector3(2.3,1.7,5.),Vector3(0,.95,0))
	var file := "res://first_watch/kit/%s.glb" % spot[0]
	if covered or ResourceLoader.has_cached(file):
		haul(spot,at,load(file))
		return
	ResourceLoader.load_threaded_request(file,"PackedScene")
	coming.append([file,spot,at])
var covered := false
var coming := []


func haul(spot: Array, at: Transform3D, model: PackedScene) -> void:
	if model == null:
		push_error("Missing burnt truck scene")
		return
	var truck: Node3D = model.instantiate()
	truck.name = "Wreck"
	truck.transform = at
	for part: MeshInstance3D in truck.find_children("*","MeshInstance3D",true,false):
		if spot[6] and part.name=="FrontWheel_L" or (spot[4]>0. and part.name=="BackWheels"):
			part.visible = false
		var skin: BaseMaterial3D = part.mesh.surface_get_material(0)
		if skin!=null and wreck.get_shader_parameter("atlas")==null:
			wreck.set_shader_parameter("atlas",skin.albedo_texture)
		part.material_override = wreck
		part.visibility_range_end = 120.
		part.lod_bias = .3 if phone else .7
	add_child(truck,true)


func paint(sheet: Texture2D, ground: Callable) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.mesh = QuadMesh.new()
	batch.instance_count = daubs.size()+spills.size()
	for i in daubs.size():
		var d: Array = daubs[i]
		var turned := Basis(Vector3.UP,deg_to_rad(d[4]))*Basis(Vector3.BACK,deg_to_rad(d[7]))
		batch.set_instance_transform(i,Transform3D(turned.scaled_local(Vector3(d[5],d[5],1)),Vector3(d[1],ground.call(d[1],d[3])+d[2],d[3])))
		var tone := Color(d[6])
		batch.set_instance_color(i,tone if phone else tone.srgb_to_linear())
		batch.set_instance_custom_data(i,Color(d[0],0,0,0))
	for i in spills.size():
		var d: Array = spills[i]
		var turned := Basis(Vector3.UP,deg_to_rad(d[3]))*Basis(Vector3.RIGHT,-PI/2.)
		batch.set_instance_transform(daubs.size()+i,Transform3D(turned.scaled_local(Vector3(d[4],d[4],1)),Vector3(d[1],ground.call(d[1],d[2])+.035,d[2])))
		var tone := Color(d[5])
		batch.set_instance_color(daubs.size()+i,tone if phone else tone.srgb_to_linear())
		batch.set_instance_custom_data(daubs.size()+i,Color(d[0],0,0,0))
	var node := MultiMeshInstance3D.new()
	node.name = "Daubs"
	node.multimesh = batch
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/look/daub.gdshader")
	mat.set_shader_parameter("daubs",sheet)
	mat.set_shader_parameter("grime",preload("res://world/look/maps/grime.png"))
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 120.
	add_child(node)


func card(at: Vector3, size: Vector2, shader: Shader) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.center_offset = Vector3(0,.5,0)
	node.mesh = quad
	node.transform = Transform3D(Basis.from_scale(Vector3(size.x,size.y,1)),at)
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("grime",preload("res://world/look/maps/grime.png"))
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The card turns and leans in the shader, so its own box is no guide to what shows.
	node.extra_cull_margin = maxf(size.x,size.y)*.6
	add_child(node,true)
	return node


func burn(at: Vector3, size: Vector2, reek: float, sparky: bool) -> void:
	card(at,size,preload("res://world/look/fire.gdshader")).name = "Fire"
	if reek>0.:
		plume(at+Vector3(0,.7,0),Vector2(size.x*1.55,size.y*4.4),reek)
	if sparky:
		sparks(at)
	glow(at+Vector3(0,.55,0),6.,1.1)


func glow(at: Vector3, reach: float, strength: float, tone := Color(1.,.55,.25)) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = tone
	lamp.omni_range = reach
	lamp.light_energy = strength*(.5 if phone else 1.)
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 45.+reach
	lamp.distance_fade_length = 15.
	lamp.set_meta("bright",lamp.light_energy)
	add_child(lamp)
	flames.append(lamp)


func sparks(at: Vector3) -> void:
	var out := CPUParticles3D.new()
	out.name = "Sparks"
	out.position = at+Vector3(0,.5,0)
	out.amount = 9 if phone else 22
	out.lifetime = 2.2
	out.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	out.emission_sphere_radius = .22
	out.direction = Vector3(.25,1,.1)
	out.spread = 22.
	out.gravity = Vector3(.35,.5,.1)
	out.initial_velocity_min = .7
	out.initial_velocity_max = 1.9
	out.scale_amount_min = .4
	var dot := QuadMesh.new()
	dot.size = Vector2(.030,.030)
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	hot.albedo_color = Color(1.,.48,.12) if phone else Color(2.4,.85,.18)
	# A round ember with a soft edge, not a white square.
	var ember := Gradient.new()
	ember.colors = [Color(1,1,1,1),Color(1,.6,.3,.55),Color(1,.3,.05,0)]
	ember.offsets = [0.,.35,1.]
	var spot := GradientTexture2D.new()
	spot.gradient = ember
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(.5,.5)
	spot.fill_to = Vector2(1.,.5)
	spot.width = 32
	spot.height = 32
	hot.albedo_texture = spot
	hot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hot.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dot.material = hot
	out.mesh = dot
	out.visibility_range_end = 45.
	add_child(out,true)


func plume(at: Vector3, size: Vector2, thick: float) -> void:
	var node := card(at,size,preload("res://world/look/smoke.gdshader"))
	node.name = "Smoke"
	node.material_override.set_shader_parameter("thick",thick)


# Work that can wait a few frames: one piece of it a tick, in order, or all of it at once behind a loading screen.
func later(job: Callable) -> void:
	if covered:
		job.call()
	else:
		jobs.append(job)
var jobs: Array[Callable] = []


# Called once a tick by the place these stand in.
func go_on() -> void:
	if not jobs.is_empty():
		jobs.pop_front().call()
		return
	if coming.is_empty():
		return
	var state := ResourceLoader.load_threaded_get_status(coming[0][0])
	if state!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		var next: Array = coming.pop_front()
		if state == ResourceLoader.THREAD_LOAD_LOADED:
			haul(next[1],next[2],ResourceLoader.load_threaded_get(next[0]) as PackedScene)
		elif ResourceLoader.has_cached(next[0]):
			haul(next[1],next[2],load(next[0]) as PackedScene)
		else:
			push_error("Failed threaded burnt truck scene: "+str(next[0]))


func _process(delta: float) -> void:
	clock += delta
	if was_dark!=dark:
		for lamp in flames:
			lamp.omni_range *= (1.+.5*dark)/(1.+.5*was_dark)
		was_dark = dark
	for i in flames.size():
		var t := clock*9.+i*13.7
		flames[i].light_energy = flames[i].get_meta("bright")*(1.+1.3*dark)*(.82+.13*sin(t)+.09*sin(t*2.63+1.)+.05*sin(t*5.1))
