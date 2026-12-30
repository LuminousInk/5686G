class_name YardSet
extends Node3D

# Authored dressing laid over the baked yard. Every collider and baked map underneath stays as it was,
# and without the local freight models the plain yard is left alone.
const Landscape = preload("res://private_preview/owner_landscape_resources.gd")
const FREIGHT := "res://archive/freight/%s.gltf"
const COLORS := {"Oxide":"oxide","Turquoise":"teal","Canary":"ochre","Ivory":"bone"}
const PROPS := [["SupplyLocker","locker"],["SaveCot","cot"],["Breach","breach_sign"]]
var game
var zone: Node3D
var services: MeshInstance3D
var hollow := ShaderMaterial.new()
var emptied := []
var dome: MeshInstance3D
var clear_of: Callable
var valley: MeshInstance3D


func setup(session) -> void:
	game = session
	zone = game.get_parent()
	name = "YardSet"
	bounce(Vector3(-45,150,70),Color("b9c6e0"),.55)
	bounce(Vector3(70,-150,-45),Color("e0a877"),.5)
	for row in PROPS:
		var body: Node3D = zone.get_node(row[0])
		if Visuals.mount(body,{"mesh_path":"res://archive/prop/%s.gltf" % row[1]}):
			body.get_node("Mesh").hide()
	# Daylight through the depot doors, so Ticket is never only an outline.
	var seat: Vector3 = zone.get_node("Ticket").position
	var fill := OmniLight3D.new()
	fill.position = Vector3(seat.x+1.1,2.5,seat.z+2.6)
	fill.light_color = Color("f3e4cf")
	fill.light_energy = .75
	fill.omni_range = 5
	fill.light_specular = .3
	fill.light_cull_mask = Visuals.BOUNCED
	add_child(fill)
	if freight():
		country()
	# Civil grade is independent of optional archive freight dressing.
	if not preload("res://world/yard_earthwork.gd").build(game,zone.get_node("Bluffs")):
		# Fail closed: original baked visual and exact original concave collider remain together.
		zone.get_node("Bluffs/Mesh").show()
	if dome and clear_of.is_valid() and YardMesas.ready():
		var relief = game.corridor.relief
		var land := func(x: float, z: float) -> float: return relief.ground(x+relief.depot.x,z+relief.depot.z)
		YardMesas.build(self,land,zone.lighting.hybrid)
		valley = YardMesas.floor(land,zone.lighting.hybrid.soil())
		add_child(valley)
		if YardWilds.ready():
			YardWilds.new().build(self,game,clear_of)
		game.corridor.sectors.instantiated.connect(YardStands.dress)


# The yard's bounce lives in its baked maps, so moving things need their own in shade.
func bounce(at: Vector3, color: Color, energy: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = 700
	lamp.omni_attenuation = 0
	lamp.light_specular = 0
	lamp.light_volumetric_fog_energy = 0
	lamp.light_indirect_energy = 0
	lamp.light_cull_mask = Visuals.BOUNCED
	add_child(lamp)


func freight() -> bool:
	if game.plots.plan.get("yard_layout")!="claude_long" or not YardMoves.ready():
		return false
	for row in YardMoves.cars(game.plots.plan):
		# The bay tracks are sunk level with the shed floor.
		place(YardMoves.model(row[0]),Vector3(row[1],-YardBays.DROP if YardBays.inside(Vector3(row[1],0,row[2])) else 0.0,row[2]),row[3])
	var stacks: Array = game.cover_stacks
	for i in stacks.size():
		var row: Array = stacks[i]
		for level in int(row[3]):
			# A stack is rarely one colour, and rarely square.
			var tone: String = COLORS[row[4]] if level==0 else ["oxide","ochre","teal"][i%3]
			var turn := (90.0 if row[2] else 0.0)+(180.0 if (i+level)%2 else 0.0)+(.9 if level else 0.0)
			var at:=Vector3(row[0],level*2.58,row[1])
			# Preserve actual moved/retained cover stack positions and the existing physical boxes.
			var original:=preload("res://private_preview/authentic_container_visual.gd").mount_plot(self,tone,Vector3(6.03,2.58,2.4),at.y,turn)
			if original:
				original.position.x=at.x
				original.position.z=at.z
			else:
				place("container_"+tone,at,turn)
	zone.get_node("RollingStock/Mesh").hide()
	YardBays.pour(self,game.data("zones/roundhouse_greybox").yard.angles)
	services = zone.get_node("Services/Mesh")
	hollow.shader = Shader.new()
	hollow.shader.code = "shader_type spatial;\nvoid vertex(){VERTEX=vec3(0.);}\nvoid fragment(){discard;}"
	for i in services.mesh.get_surface_count():
		if services.mesh.surface_get_material(i).resource_name in ["Oxide","Turquoise","Canary","Ivory","Steel"]:
			emptied.append(i)
	return true


func place(id: String, at: Vector3, turn: float) -> void:
	var model := Visuals.mount(self,{"mesh_path":FREIGHT % id})
	model.position = at
	model.rotation_degrees.y = turn
	YardShade.simplify(model,id)


# The lighting inspector hands surfaces their paint back, so keep the boxes under the containers empty.
func _process(_delta: float) -> void:
	for i in emptied:
		if services.get_surface_override_material(i)!=hollow:
			services.set_surface_override_material(i,hollow)
	if dome:
		dome.visible = not game.corridor.active
	if valley:
		valley.visible = not is_instance_valid(game.corridor.terrain)


# Sky, bluffs and brush beyond the tracks.
func country() -> void:
	zone.get_node("LightProbeDummy").hide()
	# Clearer, drier air: the far tracks keep their colour and the sand holds its grain.
	var env: Environment = zone.lighting.env
	env.fog_light_color = Color("dcc8a8")
	env.fog_density = .0011
	env.volumetric_fog_density = .0016
	env.adjustment_enabled = true
	env.adjustment_saturation = .9
	env.adjustment_contrast = 1.05
	zone.lighting.exposure.auto_exposure_scale = .78
	if zone.lighting.hybrid.scanned:
		YardLight.set_day(zone,self)
	dome = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 900
	ball.height = 1800
	ball.radial_segments = 48
	ball.rings = 24
	var air := ShaderMaterial.new()
	air.shader = preload("res://world/yard_sky.gdshader")
	air.set_shader_parameter("sun",zone.lighting.sun.global_basis.z)
	if Landscape.has_texture("res://archive/yardlook/sky.webp"):
		air.set_shader_parameter("photo",Landscape.load_texture("res://archive/yardlook/sky.webp"))
		air.set_shader_parameter("pictured",true)
	air.render_priority = -100
	ball.material = air
	dome.mesh = ball
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(dome)
	zone.get_node("Yucca/Mesh").hide()
	if zone.lighting.hybrid.scanned and YardPlants.ready():
		dress()
		return
	for patch in YardLand.brush(zone.get_node("Sidings/Mesh").mesh,game.cover_stacks+YardMoves.keep_clear(game.plots.plan)):
		add_child(patch)



# Photographed soil, drifts, plants and a skyline, where that art is installed.
func dress() -> void:
	var marks := YardMarks.new(game.plots.plan,game.data("zones/roundhouse_greybox"))
	add_child(marks)
	var hybrid = zone.lighting.hybrid
	hybrid.soil()
	for skin in hybrid.cache.values():
		if skin is ShaderMaterial:
			skin.set_shader_parameter("marks",marks.get_texture())
	var boxes := []
	for row in game.cover_stacks:
		boxes.append([Vector2(row[0],row[1]),Vector2(3.03,1.22),PI*.5 if row[2] else 0.0])
	var bank := MeshInstance3D.new()
	bank.name = "Drifts"
	# Sand does not bank up on ground that is kept clear for building.
	bank.mesh = YardDrift.against(boxes.filter(func(box): return not YardMoves.on_plot(game.plots.plan,box[0],4.6)))
	bank.material_override = hybrid.soil()
	bank.layers |= Visuals.BOUNCED
	bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bank)
	var taken := {}
	for p in zone.get_node("Sidings/Mesh").mesh.get_faces():
		taken[Vector2i(floori(p.x),floori(p.z))] = true
	var clear: Array = game.cover_stacks+YardMoves.keep_clear(game.plots.plan)
	var blocked := func(at: Vector2) -> bool:
		if at.y<-9 and absf(at.x)<31 and at.y>-36 or at.distance_to(Vector2(8,14))<4 or at.distance_to(Vector2(13,14.4))<4.5 or YardLot.covers(game.plots.plan,at,.6):
			return true
		for x in [-1,0,1]:
			for y in [-1,0,1]:
				if taken.has(Vector2i(floori(at.x)+x,floori(at.y)+y)):
					return true
		return clear.any(func(row): return absf(at.x-row[0])<(2.0 if row[2] else 3.8) and absf(at.y-row[1])<(3.8 if row[2] else 2.0))
	clear_of = blocked
	YardPlants.grow(self,taken,blocked,boxes,func(at: Vector2, spare: float) -> bool: return YardMoves.on_plot(game.plots.plan,at,spare))
	YardFar.build(self,game)
	loading_step()
	hybrid.cache["scrub"] = YardFar.paint


# The step by the mess hall plot is poured concrete, not a plain block.
func loading_step() -> void:
	var root := "res://archive/yardlook/concrete_"
	if not Landscape.has_texture(root+"color.webp"):
		return
	var skin := StandardMaterial3D.new()
	skin.albedo_texture = Landscape.load_texture(root+"color.webp")
	skin.albedo_color = Color(.62,.60,.56)
	skin.normal_enabled = true
	skin.normal_texture = Landscape.load_texture(root+"normal.webp")
	skin.roughness = .95
	skin.uv1_triplanar = true
	skin.uv1_scale = Vector3.ONE*.5
	zone.get_node("Step/Mesh").material_override = skin
