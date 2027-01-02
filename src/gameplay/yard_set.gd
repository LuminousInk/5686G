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
# Exact two existing lighting looks. No renderer/quality changes here.
const LENS_SUN := ["light_color","light_volumetric_fog_energy","shadow_normal_bias"]
const LENS_ENV := ["ambient_light_sky_contribution","ambient_light_color","ambient_light_energy","ssao_intensity","fog_light_color","fog_density","volumetric_fog_density","volumetric_fog_albedo","adjustment_saturation","adjustment_contrast"]
var lenses: Array[Dictionary] = []
var historical_sky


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


# One retired obstruction keeps its original dressing slot, never a body or AI cover.
func _tower_stack_retired() -> bool:
	if game.plots.plan.get("yard_layout")!="claude_long" or not YardMoves.ready() or game.cover_stacks.is_empty():
		return false
	var yard: Dictionary = game.plots.plan.yard
	var origin := Vector2(-36.6,3)
	var target := Vector2(9.4,19.6)
	var first: Array = game.cover_stacks[0]
	if Vector2(first[0],first[1]).distance_to(Vector2(-25.8,19))>=.01:
		return false
	var moved: bool = yard.stacks_moved.any(func(row):return Vector2(row[0],row[1]).distance_to(origin)<.01 and Vector2(row[2],row[3]).distance_to(target)<.01)
	var gone: bool = yard.stacks_gone.any(func(row):return Vector2(row[0],row[1]).distance_to(target)<.01)
	var active: bool = game.cover_stacks.any(func(row):return Vector2(row[0],row[1]).distance_to(origin)<.01 or Vector2(row[0],row[1]).distance_to(target)<.01)
	return moved and gone and not active


# Keep the old footprint only for deterministic brush/drift/plant dressing.
# It never enters game.cover_stacks, a collider, or a mounted container.
func _dressing_stacks() -> Array:
	var rows: Array = game.cover_stacks.duplicate()
	if _tower_stack_retired():
		rows.push_front([9.4,19.6,false,1,"Turquoise"])
	return rows


func freight() -> bool:
	if game.plots.plan.get("yard_layout")!="claude_long" or not YardMoves.ready():
		return false
	for row in YardMoves.cars(game.plots.plan):
		# The bay tracks are sunk level with the shed floor.
		place(YardMoves.model(row[0]),Vector3(row[1],-YardBays.DROP if YardBays.inside(Vector3(row[1],0,row[2])) else 0.0,row[2]),row[3])
	var stacks: Array = game.cover_stacks
	var slot_offset: int = int(_tower_stack_retired())
	for i in stacks.size():
		var row: Array = stacks[i]
		var slot := i+slot_offset
		for level in int(row[3]):
			# A stack is rarely one colour, and rarely square.
			var tone: String = COLORS[row[4]] if level==0 else ["oxide","ochre","teal"][slot%3]
			var turn := (90.0 if row[2] else 0.0)+(180.0 if (slot+level)%2 else 0.0)+(.9 if level else 0.0)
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
	# The storm lends and restores original lighting; retry only after it ends.
	if game.visual_preset!=int(GameSettings.value("visual_preset")):
		request_visual_preset(int(GameSettings.value("visual_preset")))
	for i in emptied:
		if services.get_surface_override_material(i)!=hollow:
			services.set_surface_override_material(i,hollow)
	if dome:
		dome.visible = not historical_owns_sky() and not game.corridor.active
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
		var common := capture_lens()
		# Keep the shared scanned-yard quality baseline for both visual styles.
		YardLight.set_day(zone,self)
		lenses = [capture_lens(),common]
		# Genuine alternate activation occurs after Session finishes setup.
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
	for patch in YardLand.brush(zone.get_node("Sidings/Mesh").mesh,_dressing_stacks()+YardMoves.keep_clear(game.plots.plan)):
		add_child(patch)

# Capture exactly the properties differing in the two existing looks. Store
# references to the original lamps, probes and fog materials, not storm parts.
func capture_lens() -> Dictionary:
	var rig = zone.lighting
	var result := {"sun":{},"env":{},"probes":{},"fills":{},"dust":{}}
	for key in LENS_SUN:
		result.sun[key] = rig.sun.get(key)
	for key in LENS_ENV:
		result.env[key] = rig.env.get(key)
	for probe in zone.get_node("RoundhouseBays").find_children("*","ReflectionProbe",true,false):
		result.probes[probe] = [probe.ambient_mode,probe.ambient_color,probe.ambient_color_energy]
	for node in get_children():
		if node is OmniLight3D and node.omni_range>600:
			result.fills[node] = node.light_energy
	for fog in zone.find_children("*","FogVolume",true,false):
		if fog.material is FogMaterial:
			result.dust[fog.material] = [fog.material.density,fog.material.albedo]
	return result


func apply_lens(profile: Dictionary) -> void:
	var rig = zone.lighting
	var hours = game.director.hours if is_instance_valid(game.director) else null
	var level: float = hours.filled if hours else 1.
	var narrated: bool = is_instance_valid(hours) and not hours.now.is_empty()
	# On low-end/mobile, Picture retains its established readability fallback.
	var simple: bool = is_instance_valid(game.front) and Picture.simple()
	for key in LENS_SUN:
		var value = profile.sun[key]
		if key=="light_color" and narrated:
			value *= hours.now[4]
		rig.sun.set(key,value)
	if is_instance_valid(hours) and hours.strength>=0:
		hours.colour = profile.sun.light_color
	for key in LENS_ENV:
		var value = profile.env[key]
		if key=="adjustment_saturation" and narrated:
			continue # Hours is still author of the active story grade.
		if key in ["ambient_light_color","ambient_light_energy"] and simple:
			continue
		if key=="ambient_light_energy":
			if is_instance_valid(hours) and not hours.bounced.is_empty():
				hours.ambient = value
			if is_instance_valid(game.front):
				Picture.ambient = value
			value *= level
		rig.env.set(key,value)
	for probe in profile.probes:
		if not is_instance_valid(probe):
			continue
		var state: Array = profile.probes[probe]
		probe.ambient_mode = state[0]
		probe.ambient_color = state[1]
		probe.ambient_color_energy = state[2]*level if state[0]==ReflectionProbe.AMBIENT_COLOR else state[2]
	for fill in profile.fills:
		if not is_instance_valid(fill):
			continue
		var energy: float = profile.fills[fill]
		if is_instance_valid(hours) and hours.bounced.has(fill):
			hours.bounced[fill] = energy
		fill.light_energy = energy*maxf(level,.3)
	for material in profile.dust:
		if is_instance_valid(material):
			material.density = profile.dust[material][0]
			material.albedo = profile.dust[material][1]


# The alternate snapshot dates to selection time, not the present hour.
# Recast only the currently owned scalar values after restoring Claude.
func restore_current_hour() -> void:
	if not is_instance_valid(game.director) or not is_instance_valid(game.director.hours):
		return
	var hours: Hours = game.director.hours
	var rig = zone.lighting
	if hours.strength>=0.:
		var current: Array = hours.now if hours.now.size()>7 else Hours.LOOKS.plain
		rig.sun.light_energy = hours.strength*float(current[5])
		rig.sun.light_color = hours.colour*current[4]
	if not hours.bounced.is_empty():
		rig.env.fog_light_energy = maxf(hours.filled,.12)
		# An unscanned yard has no photographed lens table to rebase ambient.
		if lenses.is_empty() and not (is_instance_valid(game.front) and Picture.simple()):
			rig.env.ambient_light_energy = hours.ambient*hours.filled


func historical_owns_sky() -> bool:
	return game.visual_preset==1 and is_instance_valid(historical_sky) and historical_sky.wants_own_yard_sky()


func refresh_profile_domes() -> void:
	if dome:
		dome.visible = not historical_owns_sky() and not game.corridor.active
	if is_instance_valid(game.director):
		var night: NightYard = game.director.hours.yard
		if is_instance_valid(night):
			night.dome.visible = night.amount>.12 and not historical_owns_sky()


func historical_ready() -> bool:
	if is_instance_valid(historical_sky):
		return true
	if not GameSettings.visual_available():
		return false
	var module = load("res://rendering/hyperrealism_preset.gd")
	historical_sky = module.new()
	game.add_child(historical_sky)
	if not historical_sky.setup(game):
		historical_sky.queue_free()
		historical_sky = null
		return false
	return true


func unavailable_preset() -> bool:
	GameSettings.visual_pending = false
	GameSettings.visual_unavailable = true
	GameSettings.book.visual_preset = float(game.visual_preset)
	GameSettings.save()
	game.notify("Visual preset unavailable on this renderer or missing resources.")
	return false


func request_visual_preset(preset: int) -> bool:
	if game.visual_preset==preset:
		GameSettings.visual_pending = false
		return true
	if preset<0 or preset>=GameSettings.VISUAL_PRESETS.size():
		return unavailable_preset()
	if is_instance_valid(game.storm) and game.storm.phase!=Weather.Phase.CALM:
		GameSettings.visual_pending = true
		return false
	if preset==1 and not GameSettings.visual_available():
		return unavailable_preset()
	if preset==1:
		if not historical_ready():
			return unavailable_preset()
		# Restore the shared exterior before Hyperrealism takes its lens.
		if is_instance_valid(game.corridor) and is_instance_valid(game.corridor.look):
			game.corridor.look.suspend_visual_ownership()
		if lenses.size()==2:
			apply_lens(lenses[1])
		if not historical_sky.set_selected(true):
			if lenses.size()==2:
				apply_lens(lenses[0])
			return unavailable_preset()
	else:
		if is_instance_valid(historical_sky) and not historical_sky.set_selected(false):
			return unavailable_preset()
		if lenses.size()==2:
			apply_lens(lenses[0])
		restore_current_hour()
		# Claude classic is the same lens with none of the look's own sky, light or ground.
		if preset==2 and is_instance_valid(game.corridor) and is_instance_valid(game.corridor.look):
			game.corridor.look.suspend_visual_ownership()
	if is_instance_valid(game.corridor) and is_instance_valid(game.corridor.daylight):
		preload("res://world/garden.gd").visual_preset(game.corridor.daylight,preset)
	game.visual_preset = preset
	refresh_profile_domes()
	var was_pending := GameSettings.visual_pending
	GameSettings.visual_pending = false
	GameSettings.visual_unavailable = false
	if was_pending:
		game.notify("Visual preset applied: "+GameSettings.text("visual_preset"))
	return true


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
	var dressing := _dressing_stacks()
	for row in dressing:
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
	var clear: Array = dressing+YardMoves.keep_clear(game.plots.plan)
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
