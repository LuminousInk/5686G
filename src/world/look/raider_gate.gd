extends Node3D
# The Stockyards gate as the Syndicate holds it: barricades, lookouts, wire, skulls, wrecks, fires and smoke.
# Everything here is set round what was there before. The lane, doors, stalls, people and quest pieces stay clear.
# Places are metres from the sector's own origin; the gate stands at z 35 and faces +z.
const ORIGIN := Vector3(-2609,0,-5958)
const KIT := "res://world/look/maps/scrap.glb"
# piece: [x, z, turn in degrees, height over the ground, size]
const SET := {
	"wall_a":[[-13.3,36.6,4.,0.,1.15],[11.6,38.,-9.,0.,1.15],[-25.4,39.6,16.,0.,1.1]],
	"wall_b":[[3.5,36.8,-5.,0.,1.15],[-21.4,38.2,10.,0.,1.15]],
	"wall_c":[[15.5,39.,-16.,0.,1.],[-29.2,41.,22.,0.,1.],[-16.6,29.5,188.,0.,1.],[-21.5,17.2,92.,0.,1.]],
	"hedgehog":[[-12.,42.,20.,0.,1.],[1.6,43.2,75.,0.,1.],[-12.6,47.6,130.,0.,1.],[3.2,49.,10.,0.,1.],[-11.8,24.5,50.,0.,.9]],
	"stakes":[[-19.6,45.,18.,0.,1.],[11.2,45.4,-18.,0.,1.],[-14.2,46.9,24.,0.,.95],[5.4,47.4,-20.,0.,.95],[-14.6,-8.,95.,0.,.95],[-33.5,-5.,150.,0.,.95]],
	"tower":[[-22.6,33.4,8.,0.,1.],[12.6,33.6,-8.,0.,1.]],
	"fire_drum":[[-11.9,38.9,0.,0.,1.],[1.5,39.3,90.,0.,1.],[-17.6,47.2,40.,0.,1.],[-11.8,13.,0.,0.,1.],[2.4,-9.,0.,0.,1.]],
	"drums":[[-19.9,41.2,30.,0.,1.],[4.6,40.6,200.,0.,1.],[13.8,45.8,80.,0.,1.],[-23.2,13.,30.,0.,1.],[-23.4,-4.,100.,0.,1.],[-26.6,-7.8,0.,0.,1.],[23.8,-3.,60.,0.,1.]],
	"tyres":[[-11.8,39.9,0.,0.,1.],[2.2,41.,140.,0.,1.],[-24.2,43.6,60.,0.,1.],[8.9,47.6,20.,0.,1.],[-23.,27.6,0.,0.,1.],[-17.6,-7.4,70.,0.,1.]],
	"pike_a":[[-12.2,44.2,10.,0.,1.],[3.1,45.6,-20.,0.,1.],[-17.4,50.,30.,0.,1.],[-12.,17.,90.,0.,1.],[1.6,11.,-80.,0.,1.],[-12.2,-12.,70.,0.,1.]],
	"pike_b":[[-14.,45.2,25.,0.,1.],[5.,46.6,-10.,0.,1.],[2.2,46.6,10.,0.,.94],[-12.4,7.,80.,0.,1.],[1.6,1.,-70.,0.,1.],[1.6,-20.,-90.,0.,1.]],
	"cage":[[-12.2,35.9,20.,9.,1.35],[2.4,35.9,-35.,9.,1.35],[-16.8,7.4,10.,7.8,1.35],[-28.,7.2,70.,7.8,1.35],[9.4,7.2,-20.,7.8,1.35],[21.,7.4,40.,7.8,1.35]],
	"cow":[[-17.,36.66,0.,9.,1.7],[7.,36.66,0.,9.,1.7],[-24.9,20.5,90.,5.6,2.],[14.9,21.,-90.,5.8,2.],[-23.8,-8.9,0.,6.9,2.2],[16.9,-8.9,0.,6.9,2.2]],
	"cow_b":[[-13.1,37.25,6.,3.2,1.2],[3.3,37.4,-6.,3.4,1.2]],
	"bags":[[-15.,39.,6.,0.,1.],[5.2,39.,-6.,0.,1.],[-20.,-7.6,0.,0.,1.]],
	"rubble_a":[[-19.,37.4,0.,0.,1.],[9.2,37.2,120.,0.,1.],[-24.6,47.,70.,0.,1.],[-23.6,20.5,40.,0.,1.],[-34.,-7.,0.,0.,1.],[24.,-7.2,70.,0.,1.]],
	"rubble_b":[[-16.4,45.,0.,0.,.9],[7.6,44.8,50.,0.,.9],[14.6,42.4,200.,0.,1.],[-23.4,2.,10.,0.,1.]],
	"trash_a":[[-8.6,45.,0.,0.,1.],[-14.,49.,80.,0.,1.],[4.6,41.,170.,0.,1.],[-9.6,29.,30.,0.,1.],[-14.,2.,200.,0.,1.],[-4.,-6.,20.,0.,1.]],
	"trash_b":[[-1.4,48.2,0.,0.,1.],[-18.6,43.,120.,0.,1.],[.6,30.,60.,0.,1.],[8.,50.,200.,0.,1.],[-16.,11.,0.,0.,1.],[-7.,16.,100.,0.,1.],[-2.,-16.,40.,0.,1.]],
	"chains":[[-9.,35.5,0.,8.6,1.],[-1.,35.5,40.,8.6,1.],[-24.6,8.,0.,7.8,1.2],[14.6,8.,0.,7.8,1.2]],
	"wire":[[-16.,35.9,0.,11.7,1.],[6.5,35.9,0.,11.7,1.]],
	"teeth":[[-14.,35.9,0.,11.55,1.],[-10.,35.9,0.,11.55,1.],[0.,35.9,0.,11.55,1.],[4.,35.9,0.,11.55,1.]],
	"crest":[[-5.,36.1,0.,11.35,1.15]],
	"collar":[[-17.,35.,0.,6.4,1.],[7.,35.,0.,6.4,1.]],
	"bones":[[-10.9,44.6,20.,0.,1.],[1.5,45.2,-30.,0.,1.],[-15.9,38.,0.,0.,1.],[-12.9,9.5,70.,0.,1.]],
	"banner":[[-17.,36.72,0.,4.9,.9],[7.,36.72,0.,4.9,.9],[-24.86,26.,90.,7.4,1.],[-24.86,15.,90.,7.4,1.],[14.86,27.,-90.,7.4,1.],[14.86,15.,-90.,7.4,1.],[-29.6,-8.84,0.,6.9,1.1],[-18.,-8.84,0.,6.9,1.1],[11.2,-8.84,0.,6.9,1.1],[22.6,-8.84,0.,6.9,1.1]]}
# What a body runs into: piece -> [size, middle].
const SOLID := {
	"wall_a":[Vector3(4.,2.7,.5),Vector3(0,1.35,0)],"wall_b":[Vector3(4.,3.,.5),Vector3(0,1.5,0)],"wall_c":[Vector3(4.,2.4,.5),Vector3(0,1.2,0)],
	"hedgehog":[Vector3(1.3,1.4,1.3),Vector3(0,.7,0)],"stakes":[Vector3(3.2,1.3,1.1),Vector3(0,.65,0)],"tower":[Vector3(2.8,8.2,2.8),Vector3(0,4.1,0)],
	"fire_drum":[Vector3(.6,.9,.6),Vector3(0,.45,0)],"drums":[Vector3(1.3,.9,1.3),Vector3(.25,.45,.2)],"tyres":[Vector3(1.5,.8,1.2),Vector3(.3,.4,.3)],
	"bags":[Vector3(3.4,.66,.5),Vector3(0,.33,0)]}
# Pieces that show from down the road, and throw the shadows that matter.
const TALL := ["wall_a","wall_b","wall_c","tower","banner","cage","crest","teeth","collar"]
# cell, x, height, z, turn, size, paint, and how tilted
const DAUBS := [
	[0,-17.,3.5,36.57,0.,2.5,"b9ad97",-4.],[1,7.,3.5,36.57,0.,2.4,"b9ad97",3.],
	[3,-13.4,1.45,36.95,4.,2.6,"c8bda6",-2.],[2,3.7,1.55,37.15,-5.,2.6,"c8bda6",2.],
	[5,11.7,1.4,38.35,-9.,1.9,"8f1d12",0.],[4,-21.4,1.5,38.55,10.,1.3,"8f1d12",12.],[1,-25.3,1.4,39.95,16.,1.8,"c8bda6",0.],
	[7,-15.45,2.1,35.4,90.,2.2,"4a0d08",0.],[6,5.45,2.3,35.4,-90.,1.9,"c8bda6",0.],[7,7.6,1.3,36.58,0.,1.7,"4a0d08",0.],
	[1,-4.9,10.15,36.42,0.,2.5,"7d130b",0.],[7,2.4,10.1,36.42,0.,2.5,"5a0d08",0.],[3,-28.6,1.2,-8.84,0.,2.,"c8bda6",2.],[0,-26.2,1.2,23.16,0.,1.9,"8f1d12",0.],[4,-20.9,2.,-8.84,0.,1.5,"8f1d12",-10.],[6,7.6,2.,-8.84,0.,2.,"c8bda6",0.],[6,-19.,1.2,23.16,0.,1.6,"c8bda6",0.],[1,13.6,1.2,23.16,0.,1.9,"8f1d12",0.],[7,10.6,1.3,-8.84,0.,1.9,"4a0d08",0.],[5,-14.,10.2,36.42,0.,2.1,"7d130b",0.]]
# On the ground: cell, x, z, turn, size, paint
const SPILLS := [[7,-4.,41.,20.,3.4,"160806"],[7,-7.6,46.6,200.,2.6,"2a0705"],[7,-1.8,37.,130.,4.2,"0d0b09"],[7,-6.2,31.,300.,3.8,"0d0b09"],[7,-9.8,43.6,80.,2.4,"330805"]]
const WRECKS := [
	["pickup",-15.6,42.6,68.,0.,Vector3(0,0,0)],["hauler",8.,42.6,-66.,0.,Vector3(0,0,0)],["pickup",17.6,44.5,20.,1.02,Vector3(0,0,92)]]
const SMOKE := [[-33.,-26.,15.,58.],[27.,-60.,22.,86.],[-9.,-120.,30.,120.]]
var phone := Picture.simple()
var scrap: ShaderMaterial
var wreck: ShaderMaterial
var flames: Array[OmniLight3D] = []
var clock := 0.


func build(relief: Callable, maps: Dictionary, pieces: PackedScene) -> void:
	name = "RaiderGate"
	scrap = coat(maps)
	wreck = coat(maps)
	wreck.set_shader_parameter("wreck",true)
	var ground := func(x: float, z: float) -> float: return relief.call(ORIGIN.x+x,ORIGIN.z+z)
	scrap.set_shader_parameter("floor_y",ground.call(-5.,40.))
	wreck.set_shader_parameter("floor_y",ground.call(-5.,40.))
	var kit: Node = pieces.instantiate()
	for id: String in SET:
		var rows: Array[Transform3D] = []
		for spot: Array in SET[id]:
			var turned := Basis(Vector3.UP,deg_to_rad(spot[2])).scaled(Vector3.ONE*spot[4])
			rows.append(Transform3D(turned,Vector3(spot[0],ground.call(spot[0],spot[1])+spot[3],spot[1])))
		var source: MeshInstance3D = kit.find_child(id,true,false)
		lay(id,rows,source.mesh)
		if SOLID.has(id):
			for at in rows:
				block(at,SOLID[id][0],SOLID[id][1])
	kit.free()
	for spot: Array in WRECKS:
		burnt(spot,ground)
	paint(maps.daub,ground)
	for spot: Array in SET.fire_drum:
		burn(Vector3(spot[0],ground.call(spot[0],spot[1])+.72,spot[1]),Vector2(.95,1.25),spot[1]>30.)
	for spot: Array in WRECKS.slice(0,1):
		burn(Vector3(spot[1],ground.call(spot[1],spot[2])+.9,spot[2]),Vector2(1.5,1.7),true)
	for spot: Array in SMOKE:
		plume(Vector3(spot[0],ground.call(spot[0],spot[1]),spot[1]),Vector2(spot[2],spot[3]),.92)
	plume(Vector3(WRECKS[0][1],ground.call(WRECKS[0][1],WRECKS[0][2])+1.9,WRECKS[0][2]),Vector2(5.,17.),.8)


func coat(maps: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/look/scrap.gdshader")
	for pair in [["metal","iron_a"],["metal_n","iron_n"],["wood","timber_a"],["wood_n","timber_n"],["stone","plaster_a"],["stone_n","plaster_n"]]:
		mat.set_shader_parameter(pair[0],maps[pair[1]])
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
		node.lod_bias = .22 if phone else .6
		node.visibility_range_end = (110. if phone else 150.) if id in TALL else (50. if phone else 85.)
		if id in ["trash_a","trash_b","wire","chains","bones","rubble_b","cow","cow_b"] or phone and not id in ["wall_a","wall_b","wall_c","tower","banner"]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node,true)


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
func burnt(spot: Array, ground: Callable) -> void:
	var truck: Node3D = load("res://first_watch/kit/%s.glb" % spot[0]).instantiate()
	truck.name = "Wreck"
	truck.transform = Transform3D(Basis(Vector3.UP,deg_to_rad(spot[3]))*Basis.from_euler(spot[5]*PI/180.)*Basis.from_euler(Vector3(.035,0,-.05)),Vector3(spot[1],ground.call(spot[1],spot[2])+spot[4]-.14,spot[2]))
	for part: MeshInstance3D in truck.find_children("*","MeshInstance3D",true,false):
		if part.name=="FrontWheel_L" or (spot[4]>0. and part.name=="BackWheels"):
			part.visible = false
		var skin: BaseMaterial3D = part.mesh.surface_get_material(0)
		if skin!=null and wreck.get_shader_parameter("atlas")==null:
			wreck.set_shader_parameter("atlas",skin.albedo_texture)
		part.material_override = wreck
		part.visibility_range_end = 120.
		part.lod_bias = .3 if phone else .7
	add_child(truck,true)
	block(truck.transform,Vector3(2.3,1.7,5.),Vector3(0,.95,0))


func paint(sheet: Texture2D, ground: Callable) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.mesh = QuadMesh.new()
	batch.instance_count = DAUBS.size()+SPILLS.size()
	for i in DAUBS.size():
		var d: Array = DAUBS[i]
		var turned := Basis(Vector3.UP,deg_to_rad(d[4]))*Basis(Vector3.BACK,deg_to_rad(d[7]))
		batch.set_instance_transform(i,Transform3D(turned.scaled_local(Vector3(d[5],d[5],1)),Vector3(d[1],ground.call(d[1],d[3])+d[2],d[3])))
		var tone := Color(d[6])
		batch.set_instance_color(i,tone if phone else tone.srgb_to_linear())
		batch.set_instance_custom_data(i,Color(d[0],0,0,0))
	for i in SPILLS.size():
		var d: Array = SPILLS[i]
		var turned := Basis(Vector3.UP,deg_to_rad(d[3]))*Basis(Vector3.RIGHT,-PI/2.)
		batch.set_instance_transform(DAUBS.size()+i,Transform3D(turned.scaled_local(Vector3(d[4],d[4],1)),Vector3(d[1],ground.call(d[1],d[2])+.035,d[2])))
		var tone := Color(d[5])
		batch.set_instance_color(DAUBS.size()+i,tone if phone else tone.srgb_to_linear())
		batch.set_instance_custom_data(DAUBS.size()+i,Color(d[0],0,0,0))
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


func burn(at: Vector3, size: Vector2, smoky: bool) -> void:
	card(at,size,preload("res://world/look/fire.gdshader")).name = "Fire"
	if smoky and size.x<1.2:
		plume(at+Vector3(0,.7,0),Vector2(1.5,5.5),.34)
	if size.x<1.2 and at.z>30.:
		sparks(at)
	var glow := OmniLight3D.new()
	glow.position = at+Vector3(0,.55,0)
	glow.light_color = Color(1.,.55,.25)
	glow.omni_range = 6.
	glow.light_energy = .55 if phone else 1.1
	glow.shadow_enabled = false
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 45.
	glow.distance_fade_length = 15.
	glow.set_meta("bright",glow.light_energy)
	add_child(glow)
	flames.append(glow)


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
	dot.size = Vector2(.022,.022)
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	hot.albedo_color = Color(1.,.48,.12) if phone else Color(4.,1.5,.3)
	dot.material = hot
	out.mesh = dot
	out.visibility_range_end = 45.
	add_child(out,true)


func plume(at: Vector3, size: Vector2, thick: float) -> void:
	var node := card(at,size,preload("res://world/look/smoke.gdshader"))
	node.name = "Smoke"
	node.material_override.set_shader_parameter("thick",thick)


func _process(delta: float) -> void:
	clock += delta
	for i in flames.size():
		var t := clock*9.+i*13.7
		flames[i].light_energy = flames[i].get_meta("bright")*(.82+.13*sin(t)+.09*sin(t*2.63+1.)+.05*sin(t*5.1))
