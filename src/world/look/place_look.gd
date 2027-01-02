extends Node
# One place, drawn as near to a photograph as the kit allows. Each place is a small script that fills in the values below.
# Surfaces change once, when the sector mounts. Sky, sun and camera change on the way in and go back on the way out.
# It never moves or swaps what stands there; a place can add its own works round it (see hold()).

const DIR := "res://world/look/maps/"
const IRON_SHEET := preload("res://rendering/materials/iron_color.png")
# What each paint in the kit is on. See surface.gdshader: 1 iron, 2 glass, 3 cloth, 4 enamel sign, 5 copper, 6 gilt, 8 masonry.
const NOWHERE := Vector4(1e6,1e6,0,1)	# where a place's own ground lies while no place shows one
const GONE := 250.	# how far past load_at a place is when its maps and models go again
const THINGS := "res://world/look/maps/props.glb"	# tools/look/things.py
const IRON := ["49362d","993c24","242325","b87b43","c44a35","282b2b","c2a686"]
const CLOTH := ["75ffc9","7ae6ff","ff7751","ba4334","daac62","417e76"]
const BLOCKY := ["star","round","calotte","roof","drum","bough"]

# ---- what a place fills in
# Coursed stone: its own colours for sawn trim and fresh breaks, and how much shelling it took.
const STONE := {
	"granite":{},
	"limestone":{"stone_mean":Vector3(.506,.427,.318),"trim_dark":Vector3(.40,.315,.215),"trim_light":Vector3(.62,.53,.40),"stone_wash":Vector3(.98,.94,.88),"fresh":Vector3(.66,.58,.45),"shelled":.13}}
var slack := 1.	# how far shadows keep off the surface that throws them: more where the sun is low and the roofs are flat
var sector := ""
var middle := Vector2.ZERO
var load_at := 700.	# how near you are when its maps are read, when it shows, and when it goes again
var enter_at := 300.
var leave_at := 360.
var wanted := ["iron_a","iron_n","earth_a","earth_n","timber_a","timber_n"]
var sky_map := "sky"
# Where the sun stands in the baked sky (tools/look/open_sky.py), and its colour through that air.
var sun_at := Vector3(-.68,.24,.62)
var sun := Vector3(.80,.53,.29)
var phone_sun := [Color(1.,.90,.78),.62]
var cast := Vector3.ONE	# the colour of the air over the clouds
var under := Vector3.ZERO	# what fires throw up at the horizon
var exposure := 2.05
var saturation := .90
var phone_power := 1.75
var haze := [Color(.62,.64,.66),.0016]
var lift := 1.	# desktop: how much the sky's light is raised in the shade
var through := .95	# how much far things take the sky's colour and not the haze's
var masonry := ["plaster",3.2]
var soot := 1.
var lush := 1.
var oak := false	# doors and shutters of it, where paint_on says 6
var plated := false	# big iron is riveted plate
var open_arch := false	# dark panels are open arches, where paint_on says 2
var faded := .70	# how far the sun has bleached the kit's cloth
var bare := false	# models with flat paint and no map of their own get surfaces too
var burn := Vector3.ONE	# what fire has done to the soil
var burning := false	# the lights in its rooms are still on
var wash := 1.	# how bright the way is beside the map it is laid with
var works_kit := "res://world/look/maps/scrap.glb"
var rooms_kit := ""	# the furniture of the rooms there
var also_kit := ""	# a second kit, for a place whose people have built elsewhere too
# Ground: map for the way through, half its width, and whether cars use it.
var way := ["asphalt",9.,1.]
var spread := Vector2(110,170)	# how far the place's own ground goes, and where it has faded out
var lane := Vector2(0,5)	# the way that must stay open: metres east of the middle, and half its width
var sow := Rect2(-36,-42,72,72)
var walk := Vector2(-33,-79)	# the corner of the ground its test walks over, from the middle; it sets out 33 and 87 metres in
var road := false	# the highway runs through the place: its ribbon and the stops beside it are drawn to match
# ----

const Originals = preload("res://world/look/originals.gd")
const OriginalModels = preload("res://world/look/works.gd")
var on := true
var world
var phone := Picture.simple()
var asked := false
var maps := {}
var skins := {}
var mounted: Node3D
var afar := 0.	# how far off the big shapes stand in for the plain blocks
var shapes: Node3D
var seen := {}
var lamps: Array[Light3D] = []
var inside := false
var bright := false	# its own sky is up
var shown := []	# its sun or its moon as it is this moment: colour, strength, where it stands
# The story's other hours. Each is the place's own sky with the light come round: what the sun's colour and strength, the
# air and the glow along the horizon (blaze: on the sun's side) are multiplied by or given, for phones and for desktop.
const HOURS := {
	"dusk":{"disc":Vector3(.085,.036,.012),"sun":[Color(1.,.70,.46),Color(1.,.80,.62)],"power":[.74,.72],"air":[Vector3(.27,.26,.33),Vector3(.33,.32,.41)],"glow":[Vector3(.020,.008,.004),Vector3(.030,.012,.006)],"under":.7,"blaze":[Vector3(.62,.27,.07),Vector3(.55,.25,.08)]},
	"moon":{"air":[Vector3(.058,.077,.120),Vector3(.092,.122,.190)],"glow":[Vector3.ZERO,Vector3.ZERO],"under":.35},
	"dawn":{"sun":[Color(1.,.96,.90),Color(1.,.94,.86)],"power":[.95,.95],"air":[],"glow":[Vector3(.040,.020,.008),Vector3(.050,.025,.010)],"under":1.}}
const MOONLIGHT := Color(.66,.77,1.)
const MOON := [.30,.32]	# how strong it is, on phones and on desktop
var turn := 1.	# how far the sky has come round from the one before; see from_before()
var was := {}
var air: ShaderMaterial
var shared: Environment
var before := {}
var soil: Object
var soil_code: Shader
var dressed: Node3D
var held: Node3D
var kit: PackedScene
var also: PackedScene
var indoors: PackedScene
var things := {}
var sowing := 0
var spray_ball: ArrayMesh
var cards: Array[Transform3D] = []
var stones: Array[Transform3D] = []
var rng := RandomNumberGenerator.new()
var patches := FastNoiseLite.new()


func setup(corridor) -> void:
	world = corridor
	on = ProjectSettings.get_setting("lone_star/look/"+sector,true) and not Originals.owns(world,sector)
	for id: String in [masonry[0],way[0]]+(["asphalt"] if road else []):
		for tail in ["_a","_n"]:
			if not id+tail in wanted:
				wanted.append(id+tail)
	wanted.append(sky_map)


# A place's own works. Called once, after its surfaces are done and before grass is sown round them.
func hold() -> Node3D:
	return null


# Floors off the ground that people walk on, for the test: height, where to set out, how far it goes, and what lies there to be picked up.
func decks() -> Array:
	return []


# Where plants find shelter: corners of walls and posts, in metres from the middle.
# The works with nothing but the big shapes in it, for a place with a neighbour that looks straight at it.
func outline() -> Node3D:
	return null


# The furniture of a room whose bare shell came with the game.
func furnish(works: Node3D, id: String) -> void:
	var room := room_of(id)
	if room==null:
		return
	works.later(func() -> void:
		if not is_instance_valid(room):
			return
		var inside_it := preload("res://world/look/room_works.gd").new()
		inside_it.furnish(room,id,maps,indoors)
		works.add_child(inside_it)
		inside_it.global_transform = Transform3D(Basis.IDENTITY,inside_it.origin))


func room_of(id: String) -> Node3D:
	for node: Node in world.sectors.loaded[sector].get_children():
		if node is Marker3D and id in node.name and node.has_node("PermanentShell/FloorCenter"):
			return node
	return null


# The floor of that room, for the test that walks it.
func deck_of(id: String, half: Vector2, door: Vector2, tags: Array) -> Dictionary:
	var room := room_of(id)
	if room==null:
		return {}
	var at: Vector3 = room.get_node("PermanentShell/FloorCenter").global_position
	var things := []
	for slot: Node in world.sectors.loaded[sector].get_children():
		if slot is Node3D and tags.any(func(tag): return slot.get_meta("asset_tag","").begins_with(tag)) and absf(slot.global_position.x-at.x)<half.x and absf(slot.global_position.z-at.z)<half.y:
			things.append(slot.global_position)
	return {"y":at.y,"start":Vector2(at.x,at.z)+door,"area":Rect2(Vector2(at.x,at.z)-half,half*2.),"things":things,"share":.55}


func bare_works(script: GDScript) -> Node3D:
	var works: Node3D = script.new()
	for list in ["pieces","solid"]:
		works.set(list,{})
	for list in ["daubs","spills","wrecks","fires","glows","smoke"]:
		works.set(list,[])
	works.build(relief,maps,kit)
	works.name = "Outline"
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	return works


func shelter() -> Array:
	return []


func relief(x: float, z: float) -> float:
	var y: float = world.relief.grade(x-world.position.x,z-world.position.z)
	# What you stand on is the eight-metre mesh. In a crater the survey's own curve runs up to a metre off it.
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,y+6.,z),Vector3(x,y-3.,z)))
	return hit.position.y if not hit.is_empty() and hit.collider is Terrain3D else y


func update(at: Vector3, nearest := true) -> void:
	if not on:
		return
	var far := Vector2(at.x,at.z).distance_to(middle)
	if far<load_at and not asked:
		asked = true
		for id: String in wanted:
			ResourceLoader.load_threaded_request(path(id),"Texture2D")
		ResourceLoader.load_threaded_request(works_kit,"PackedScene")
		ResourceLoader.load_threaded_request(THINGS,"PackedScene")
		for id: String in [also_kit,rooms_kit]:
			if not id.is_empty():
				ResourceLoader.load_threaded_request(id,"PackedScene")
	if far>load_at+GONE and not inside and kit!=null and not world.sectors.loaded.has(sector) and not world.sectors.building.has(sector):
		release()
	if not asked or not ready_maps():
		return
	if world.sectors.loaded.has(sector):
		mount(world.sectors.loaded[sector])
	if is_instance_valid(held):
		held.go_on()
	if not inside and nearest and far<enter_at and is_instance_valid(world.daylight) and is_instance_valid(mounted):
		world.look.country.leave()
		enter()
		# Its own pieces go up from the next tick on.
		if not world.sectors.budget.travel:
			return
	elif inside and far>leave_at:
		leave()
	if turn<1.:
		ease_in()
	# From the next place along, the big shapes already stand here in place of their plain blocks.
	if afar>0. and far<afar and not inside and seen.has("all") and not seen.has("held") and not seen.has("afar"):
		seen["afar"] = true
		shapes = outline()
	if inside:
		if world.look.ground_allowed():
			ground()
		elif soil!=null:
			unground()
		if road and seen.has("all") and not world.look.country.on:
			wayside()
		if seen.has("all") and not seen.has("held"):
			seen["held"] = true
			if is_instance_valid(shapes):
				shapes.queue_free()
			held = hold()
			unbox()
		elif dressed==null and seen.has("all"):
			dress()


# Far off, with nothing of the place left standing, its models and maps go too. The way back reads them in again.
func release() -> void:
	asked = false
	kit = null
	also = null
	indoors = null
	mounted = null
	dressed = null
	held = null
	shapes = null
	air = null
	maps.clear()
	skins.clear()
	things.clear()
	seen.clear()
	lamps.clear()
	cards.clear()
	stones.clear()


func path(id: String) -> String:
	if id=="daub":
		return DIR+"daub.png"
	return DIR+("phone/" if phone else "")+id+".webp"


func ready_maps() -> bool:
	if kit!=null:
		return true
	for id: String in wanted:
		if maps.has(id):
			continue
		if ResourceLoader.load_threaded_get_status(path(id))==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		maps[id] = ResourceLoader.load_threaded_get(path(id))
		if maps[id]==null:
			push_error("Missing look map "+path(id))
			on = false
			return false
	for id: String in [works_kit,THINGS,also_kit,rooms_kit]:
		if not id.is_empty() and ResourceLoader.load_threaded_get_status(id)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
	var props: PackedScene = ResourceLoader.load_threaded_get(THINGS) as PackedScene
	var works: PackedScene = ResourceLoader.load_threaded_get(works_kit) as PackedScene
	var other: PackedScene = null
	var rooms: PackedScene = null
	if not also_kit.is_empty():
		other = ResourceLoader.load_threaded_get(also_kit) as PackedScene
	if not rooms_kit.is_empty():
		rooms = ResourceLoader.load_threaded_get(rooms_kit) as PackedScene
	if props == null or works == null or (not also_kit.is_empty() and other == null) or (not rooms_kit.is_empty() and rooms == null):
		push_error("Missing look scene kit for "+sector)
		on = false
		return false
	var shelf: Node = props.instantiate()
	for thing: MeshInstance3D in shelf.find_children("*","MeshInstance3D",true,false):
		things[String(thing.name)] = thing.mesh
	shelf.free()
	also = other
	indoors = rooms
	kit = works
	return true


# ---- surfaces

func skin(style: String) -> Material:
	if skins.has(style):
		return skins[style]
	var mat: Material
	if style=="sprig":
		mat = ShaderMaterial.new()
		mat.shader = preload("res://world/look/grass.gdshader")
		mat.set_shader_parameter("plants",preload("res://world/look/maps/grass.png"))
	elif style=="leaves":
		mat = ShaderMaterial.new()
		mat.shader = preload("res://world/look/leaves.gdshader")
		mat.set_shader_parameter("sprays",preload("res://world/look/maps/leaves.png"))
	elif style=="bough":
		mat = ShaderMaterial.new()
		mat.shader = preload("res://world/look/bark.gdshader")
		mat.set_shader_parameter("grime",preload("res://world/look/maps/grime.png"))
	elif style in ["lamp","beacon"]:
		# By day a bulb is glass with a faint thread in it.
		mat = StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.albedo_color = Color(.55,.52,.47)
		mat.roughness = .12
		mat.emission_enabled = true
		mat.emission = Color(1.,.72,.40)
		mat.emission_energy_multiplier = .22
	else:
		var fired := style=="brick"
		mat = ShaderMaterial.new()
		mat.shader = preload("res://world/look/surface.gdshader")
		mat.set_shader_parameter("brick",fired)
		mat.set_shader_parameter("metres",2.44 if fired else masonry[1])
		mat.set_shader_parameter("ashlar",masonry[0] in STONE and not fired)
		if STONE.has(masonry[0]):
			for part: String in STONE[masonry[0]]:
				mat.set_shader_parameter(part,STONE[masonry[0]][part])
		mat.set_shader_parameter("faded",faded)
		mat.set_shader_parameter("oak",oak)
		mat.set_shader_parameter("plated",plated)
		mat.set_shader_parameter("open_arch",open_arch)
		if open_arch:
			mat.set_shader_parameter("inside_floor",world.relief.grade(middle.x-world.position.x,middle.y-world.position.z))
		mat.set_shader_parameter("wood",maps.timber_a)
		mat.set_shader_parameter("wood_n",maps.timber_n)
		mat.set_shader_parameter("soot",soot)
		mat.set_shader_parameter("boxed",not style in BLOCKY)
		mat.set_shader_parameter("drum",style=="drum")
		mat.set_shader_parameter("skin",maps["brick_a" if fired and maps.has("brick_a") else masonry[0]+"_a"])
		mat.set_shader_parameter("skin_n",maps["brick_n" if fired and maps.has("brick_n") else masonry[0]+"_n"])
		mat.set_shader_parameter("metal",maps.iron_a)
		mat.set_shader_parameter("metal_n",maps.iron_n)
		mat.set_shader_parameter("grime",preload("res://world/look/maps/grime.png"))
	skins[style] = mat
	return mat


func paint_on(tone: String, size: Vector3) -> int:
	# The same dark paint is used on posts and on window panes. Panes are the tall, wide ones.
	if tone=="242325" and size.y>3.3 and maxf(size.x,size.z)>2.5:
		return 2
	if tone=="e8c898" and size.x>9. and size.y>1.9 and size.y<2.3:
		return 4
	if tone in IRON:
		return 1
	return 3 if tone in CLOTH else 8


func mount(root: Node3D) -> void:
	if mounted!=root:
		mounted = root
		seen.clear()
		lamps.clear()
		dressed = null
		held = null
		sowing = 0
		cards.clear()
		stones.clear()
	elif seen.has("all"):
		return
	if Engine.get_physics_frames()%4!=0 and not world.sectors.budget.travel:
		return
	var last: bool = not world.sectors.building.has(sector) and world.sectors.pending==null and world.sectors.steps.is_empty()
	const Civic = preload("res://world/civic.gd")
	var until := Time.get_ticks_usec()+(1000000 if world.sectors.budget.travel else 2500)
	for group: MultiMeshInstance3D in root.find_children("*","MultiMeshInstance3D",true,false):
		if seen.has(group):
			continue
		if Time.get_ticks_usec()>until:
			return
		seen[group] = true
		if OriginalModels.preserve_model(group):
			continue
		if bare and group.material_override is StandardMaterial3D and not Civic.materials.values().has(group.material_override):
			weather(group)
			continue
		for style: String in Civic.materials:
			if group.material_override==Civic.materials[style]:
				repaint(group,style)
				break
	if bare:
		for part: GeometryInstance3D in root.find_children("*","MeshInstance3D",true,false):
			if not seen.has(part):
				if Time.get_ticks_usec()>until:
					return
				seen[part] = true
				if not OriginalModels.preserve_model(part):
					weather(part)
		for sign: Label3D in root.find_children("*","Label3D",true,false):
			if not seen.has(sign):
				# Lettering on a wall is old paint in the same light as the wall.
				seen[sign] = true
				if OriginalModels.preserve_model(sign):
					continue
				sign.shaded = true
				sign.modulate *= Color(.60,.52,.40)
	for lamp: Light3D in root.find_children("*","OmniLight3D",true,false)+root.find_children("*","SpotLight3D",true,false):
		if OriginalModels.preserve_model(lamp):
			continue
		if not lamp in lamps:
			lamps.append(lamp)
			if bright:
				dim(lamp,true)
	if last:
		seen["all"] = true


# ---- the road and what stands beside it. Both come in with the road, mile by mile, not with the place.

var ribbons := {}	# by instance id: [strip, its own material]. Strips go with their mile, and a freed node makes a bad key.
var stops := {}

func wayside() -> void:
	for mile: Node3D in world.chunks.values():
		if not world.look.ground_allowed():
			break
		for strip: MeshInstance3D in pavement_of(mile):
			if strip.material_override is ShaderMaterial and strip.material_override.shader==preload("res://world/pavement.gdshader") and not ribbons.has(strip.get_instance_id()):
				if Originals.road_deck(strip.material_override.get_shader_parameter("road_deck")):
					continue
				ribbons[strip.get_instance_id()] = [strip,strip.material_override]
				strip.material_override = tar(strip.material_override)
	for anchor: Node3D in world.wayside.active.values():
		if stops.has(anchor.get_instance_id()) or Vector2(anchor.global_position.x,anchor.global_position.z).distance_to(middle)>load_at:
			continue
		stops[anchor.get_instance_id()] = true
		const Civic = preload("res://world/civic.gd")
		for part: GeometryInstance3D in anchor.find_children("*","GeometryInstance3D",true,false):
			if OriginalModels.preserve_model(part):
				continue
			if part is Label3D:
				part.shaded = true
				part.modulate *= Color(.60,.52,.40)
				continue
			var style = Civic.materials.find_key(part.material_override) if part is MultiMeshInstance3D else null
			if style!=null:
				repaint(part,style)
			elif part is MeshInstance3D or part is MultiMeshInstance3D and part.material_override is StandardMaterial3D:
				weather(part)


func pavement_of(mile: Node3D) -> Array:
	var out := []
	for body in mile.get_children():
		if body.name.contains("Pavement"):
			out.append_array(body.find_children("*","MeshInstance3D",true,false))
	return out


func tar(from: ShaderMaterial) -> ShaderMaterial:
	var wide: float = from.get_shader_parameter("road_radius")
	var key := "road %.2f" % wide
	if not skins.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://world/look/road.gdshader")
		for pair in [["road","asphalt_a"],["road_n","asphalt_n"],["soil","earth_a"],["soil_n","earth_n"]]:
			mat.set_shader_parameter(pair[0],maps[pair[1]])
		mat.set_shader_parameter("grime",preload("res://world/look/maps/grime.png"))
		mat.set_shader_parameter("road_radius",wide)
		mat.set_shader_parameter("burn",burn)
		skins[key] = mat
	return skins[key]


# Where the game still shows a plain block for a small thing, show the thing. Pieces go by the block's size in centimetres.
# The block stays as it was for everything else: it stops you, it can be used or taken, and far off it still stands in.
func unbox() -> void:
	for slot: Node in mounted.get_children():
		if not slot is StaticBody3D or OriginalModels.preserve_model(slot) or not slot.get_meta("placeholder_pending",false):
			continue
		var size: Array = slot.get_meta("fallback_greybox").size
		var id := "%dx%dx%d" % [roundi(size[0]*100.),roundi(size[1]*100.),roundi(size[2]*100.)]
		var visual: Node3D = slot.get_node_or_null("VisualRoot")
		if not things.has(id) or visual==null or visual.get_child_count()!=1 or not visual.get_child(0) is MeshInstance3D:
			continue
		var block: MeshInstance3D = visual.get_child(0)
		if OriginalModels.preserve_model(block):
			continue
		var reach := (26. if phone else 50.)*clampf(size.max(),.6,2.6)
		weather(block)
		block.visibility_range_begin = reach
		var thing := MeshInstance3D.new()
		thing.name = "Thing"
		thing.mesh = things[id]
		thing.material_override = held.scrap
		thing.lod_bias = .5 if phone else 1.
		thing.visibility_range_end = reach
		if size.max()<.5 or phone and size.max()<1.2:
			thing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.add_child(thing)
		if phone and size.max()>2.5:
			# The phone's shadow map is too coarse for a curved body to shade itself: a slightly smaller copy casts for it.
			var middle: Vector3 = thing.mesh.get_aabb().get_center()
			var small := Vector3(.95,.95,.88) if size[0]>size[2] else Vector3(.88,.95,.95)
			var cast_by: MeshInstance3D = thing.duplicate()
			cast_by.transform = Transform3D(Basis.from_scale(small),middle-middle*small)
			cast_by.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			cast_by.lod_bias = .2
			thing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			thing.add_child(cast_by)


# A model that stands outside the shared kit: flat paint becomes worn iron, or masonry where it is as big as a wall.
func weather(part: GeometryInstance3D) -> void:
	if OriginalModels.preserve_model(part):
		return
	var many := part is MultiMeshInstance3D
	var mesh: Mesh = part.multimesh.mesh if many else part.mesh
	if mesh==null:
		return
	var box := mesh.get_aabb()
	for i in mesh.get_surface_count():
		var flat: StandardMaterial3D = part.material_override as StandardMaterial3D if many or part.material_override!=null else part.get_active_material(i) as StandardMaterial3D
		if flat==null or flat.albedo_texture!=null and flat.albedo_texture!=IRON_SHEET or flat.emission_enabled or flat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or flat.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED:
			continue
		# The old sheet-iron picture is laid over doubled paint.
		var tone := flat.albedo_color if flat.albedo_texture==null else flat.albedo_color*(1./2.1)
		# Twenty summers have been at it.
		tone = tone.lerp(Color(tone.v,tone.v,tone.v)*.8,.32)*.80
		var key := "%s %s %s %s" % [tone.to_html(false),box,mesh is BoxMesh,many]
		if not skins.has(key):
			var mat: ShaderMaterial = skin("loose").duplicate()
			mat.set_shader_parameter("loose",true)
			mat.set_shader_parameter("loose_paint",Vector3(tone.r,tone.g,tone.b))
			mat.set_shader_parameter("loose_kind",8 if not many and box.size[box.size.max_axis_index()]>6. and box.size[box.size.min_axis_index()]>.35 else 1)
			mat.set_shader_parameter("loose_size",box.size)
			mat.set_shader_parameter("loose_heart",box.get_center())
			mat.set_shader_parameter("boxed",mesh is BoxMesh)
			skins[key] = mat
		if part.material_override!=null:
			part.material_override = skins[key]
			return
		part.set_surface_override_material(i,skins[key])


func repaint(group: MultiMeshInstance3D, style: String) -> void:
	if OriginalModels.preserve_model(group):
		return
	var rows := group.multimesh
	group.material_override = skin(style)
	if style=="sprig":
		leaf_out(group)
	if style=="bough":
		var limb := CylinderMesh.new()
		limb.height = 1.
		limb.radial_segments = 9 if phone else 14
		limb.rings = 0
		limb.top_radius = .31
		rows.mesh = limb
	if style in ["brick","sprig","bough","lamp","beacon"]:
		return
	# People wear cloth, leather and their own skin.
	var body := group.get_parent().get_parent()
	var person: bool = body!=null and str(body.get_meta("asset_tag","")).begins_with("npc.")
	for i in rows.instance_count:
		var tint := rows.get_instance_color(i)
		tint.a = (7 if person else paint_on(tint.to_html(false),rows.get_instance_transform(i).basis.get_scale()))/8.
		rows.set_instance_color(i,tint)
	if style=="drum":
		# Sixteen sides read as a drum only from far off.
		var round_drum := CylinderMesh.new()
		round_drum.height = 1
		round_drum.radial_segments = 32 if phone else 48
		round_drum.rings = 0
		rows.mesh = round_drum


# The kit draws grass and tree crowns with the same card. Only the crowns are this tall: grass.gdshader folds those
# cards away, and they get leaves here.
# Four crossed cards stood for each bunch of leaves, and one loose ball of sprays takes their place.
func leaf_out(group: MultiMeshInstance3D) -> void:
	var rows := group.multimesh
	var bunches: Array[Transform3D] = []
	var turn := RandomNumberGenerator.new()
	turn.seed = 71
	var last_at := Vector3.INF
	for i in rows.instance_count:
		var card := rows.get_instance_transform(i)
		var size := card.basis.get_scale()
		if size.y<1.5:
			continue
		if last_at.distance_to(card.origin)>.02:
			# One big bunch of leaves and two smaller ones beside it, so no bunch is a round ball.
			for k in 3:
				var wide := size.y*(turn.randf_range(.52,.70) if k==0 else turn.randf_range(.30,.46))
				var aside := Vector3.ZERO if k==0 else Vector3(turn.randfn()*.42,turn.randf_range(-.18,.34),turn.randfn()*.42)*size.y
				bunches.append(Transform3D(Basis(Vector3.UP,turn.randf()*TAU).scaled_local(Vector3(wide*1.1,wide*.72,wide*1.1)),card.origin+aside))
			last_at = card.origin
	if bunches.is_empty():
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = leaf_ball()
	batch.instance_count = bunches.size()
	for i in bunches.size():
		batch.set_instance_transform(i,bunches[i])
	var node := MultiMeshInstance3D.new()
	node.name = "Leaves"
	node.multimesh = batch
	node.material_override = skin("leaves")
	node.visibility_range_end = 430
	node.visibility_range_end_margin = 35
	group.get_parent().add_child(node)
	node.transform = group.transform
	seen[node] = true


func leaf_ball() -> ArrayMesh:
	if spray_ball!=null:
		return spray_ball
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spread := RandomNumberGenerator.new()
	spread.seed = 19
	var count := 9 if phone else 15
	for i in count:
		# Even over a ball: a golden-angle spiral, pulled in by a different amount each time.
		var high := 1.-2.*(i+.5)/count
		var out := Vector3(sqrt(1.-high*high),high,0).rotated(Vector3.UP,i*2.39996)
		var deep := spread.randf_range(.30,.95)
		var face := Basis(Quaternion(Vector3.BACK,(out+Vector3(spread.randfn(),spread.randfn(),spread.randfn())*.9).normalized()))*Basis(Vector3.BACK,spread.randf()*TAU)
		var half := spread.randf_range(.50,.78)*(1.2 if phone else 1.)
		var which := spread.randf()
		for corner: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
			var at := out*deep+face*Vector3(corner.x*2.-1.,1.-corner.y*2.,0)*half
			var lit := (at+Vector3(0,.25,0)+face.z*.35).normalized()
			tool.set_color(Color(clampf(.22+.38*at.length()+.50*at.y,0,1),which,0))
			tool.set_uv(corner)
			tool.set_normal(lit)
			tool.add_vertex(at)
	spray_ball = tool.commit()
	return spray_ball


func dim(lamp: Light3D, day: bool) -> void:
	if burning and lamp.get_parent().name==&"PermanentShell":
		return
	if day:
		lamp.set_meta("night",lamp.light_energy)
		lamp.light_energy *= .12
	elif lamp.has_meta("night"):
		lamp.light_energy = lamp.get_meta("night")
		lamp.remove_meta("night")


# ---- sky, sun and camera

func enter() -> void:
	inside = true
	light_up()


# The look's own sky, sun and lens, in place of the game's. Deep in the story's night the same clouds hang under a moon.
func light_up() -> void:
	if bright or not world.look.visual_ownership_allowed():
		return
	bright = true
	var day: Sky3D = world.daylight
	var light: DirectionalLight3D = day.sun
	shared = day.environment
	before = {"eye":day.camera_attributes,"runs":[day.is_processing(),day.tod.is_processing()],"sun":{},"clock":day.current_time}
	for key in ["light_color","light_energy","transform","light_angular_distance","directional_shadow_max_distance","shadow_normal_bias","shadow_bias","directional_shadow_blend_splits"]:
		before.sun[key] = light.get(key)
	before["motes"] = world.director.motes.mesh
	world.director.motes.mesh = ash()
	day.set_process(false)
	day.tod.set_process(false)
	day.environment = picture(shared)
	day.camera_attributes = null
	var by: String = world.look.by
	var now: Dictionary = HOURS.get(by,{})
	var set_by := 0 if phone else 1
	light.light_color = phone_sun[0] if phone else Color(1.,sun.y/sun.x,sun.z/sun.x).linear_to_srgb()
	light.light_energy = phone_sun[1] if phone else sun.x*1.75
	if by=="moon":
		light.light_color = MOONLIGHT
		light.light_energy = MOON[set_by]
	elif now:
		light.light_color *= now.sun[set_by]
		light.light_energy *= now.power[set_by]
	light.global_basis = Basis.looking_at(-stands().normalized())
	# A sun with a width would be truer, but the soft search takes in the whole mile the light looks through: lit walls
	# came out speckled and the ground lost its shadows.
	light.light_angular_distance = 0.
	if not phone:
		light.directional_shadow_blend_splits = true
		shade(light)
	if by in ["sun","dawn"]:
		for lamp in lamps:
			if is_instance_valid(lamp):
				dim(lamp,true)
	skyline(0. if by=="moon" else 1.)
	GameSettings.grade_exterior(world.game)
	shown = [light.light_color,light.light_energy,light.global_basis]
	from_before()


# Low in the same quarter at dusk, and across from it in the morning. The moon has the afternoon sun's place.
func stands() -> Vector3:
	match world.look.by:
		"dusk": return Vector3(sun_at.x,.13,sun_at.z)
		"dawn": return Vector3(-sun_at.x,sun_at.y*.9,-sun_at.z)
	return sun_at


# The story turns its clock a little in every frame, and each turn puts the game's own sun back. This answers it, last
# thing before the frame is drawn.
func keep_sun() -> void:
	var day: Sky3D = world.daylight
	day.environment.ambient_light_energy = 1.
	if is_equal_approx(day.sun.light_energy,shown[1]) and day.sun.global_basis.is_equal_approx(shown[2]) and day.sun.light_color.is_equal_approx(shown[0]):
		return
	day.sun.light_color = shown[0]
	day.sun.light_energy = shown[1]
	day.sun.global_basis = shown[2]


# Driving from one sky into the next, the light comes round in a few seconds instead of in one frame.
func from_before() -> void:
	was = world.look.last
	world.look.last = {}
	turn = 1.
	if was.is_empty() or Time.get_ticks_msec()-was.time>500:
		return
	turn = 0.
	var e: Environment = world.daylight.environment
	var light: DirectionalLight3D = world.daylight.sun
	was["to"] = {"fog_light_color":e.fog_light_color,"fog_density":e.fog_density,"fog_light_energy":e.fog_light_energy,"tonemap_exposure":e.tonemap_exposure,"adjustment_saturation":e.adjustment_saturation}
	was["to_sun"] = [light.light_color,light.light_energy,light.global_basis.get_rotation_quaternion()]
	air.set_shader_parameter("was_sky",was.sky)
	air.set_shader_parameter("was_cast",was.cast)
	air.set_shader_parameter("was_under",was.under)
	air.set_shader_parameter("was_spin",was.spin)
	air.set_shader_parameter("was_blaze",was.blaze)
	ease_in()


func ease_in() -> void:
	if not bright or not inside or not is_instance_valid(world.daylight):
		turn = 1.
		return
	var step := 1./(150. if not phone else 120.)
	var before_now := floori(turn*(20. if not phone else 6.))
	turn = minf(1.,turn+step)
	var t := smoothstep(0.,1.,turn)
	var e: Environment = world.daylight.environment
	for key: String in was.to:
		e.set(key,lerp(was.air[key],was.to[key],t))
	var light: DirectionalLight3D = world.daylight.sun
	light.light_color = was.sun[0].lerp(was.to_sun[0],t)
	light.light_energy = lerpf(was.sun[1],was.to_sun[1],t)
	if was.spin==air.get_shader_parameter("spin"):
		light.global_basis = Basis(was.sun[2].slerp(was.to_sun[2],t))
	else:
		# From one side of the sky to the other: the one goes out before the other comes up.
		light.light_energy *= absf(2.*t-1.)
		light.global_basis = Basis(was.sun[2] if t<.5 else was.to_sun[2])
	shown = [light.light_color,light.light_energy,light.global_basis]
	# Each new sky is filtered for its light again, so it moves in steps.
	if turn>=1. or floori(turn*(20. if not phone else 6.))!=before_now or turn<=step*1.5:
		air.set_shader_parameter("turn",t)


# What the next sky starts from.
func remember() -> Dictionary:
	var e: Environment = world.daylight.environment
	var light: DirectionalLight3D = world.daylight.sun
	return {"time":Time.get_ticks_msec(),"sky":maps[sky_map],"cast":air.get_shader_parameter("cast"),"under":air.get_shader_parameter("under"),"spin":air.get_shader_parameter("spin"),"blaze":air.get_shader_parameter("blaze"),"sun":[light.light_color,light.light_energy,light.global_basis.get_rotation_quaternion()],
		"air":{"fog_light_color":e.fog_light_color,"fog_density":e.fog_density,"fog_light_energy":e.fog_light_energy,"tonemap_exposure":e.tonemap_exposure,"adjustment_saturation":e.adjustment_saturation}}


# Ash on the wind: soft round flecks, where the shared ones are small squares.
func ash() -> Mesh:
	var fade := Gradient.new()
	fade.colors = [Color(1,1,1,.75),Color(1,1,1,.45),Color(1,1,1,0)]
	fade.offsets = [0.,.45,1.]
	var spot := GradientTexture2D.new()
	spot.gradient = fade
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(.5,.5)
	spot.fill_to = Vector2(1.,.5)
	spot.width = 32
	spot.height = 32
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.albedo_color = Color(.62,.60,.56)
	paint.albedo_texture = spot
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var fleck := QuadMesh.new()
	fleck.size = Vector2(.030,.030)
	fleck.material = paint
	return fleck


func leave() -> void:
	if not inside:
		return
	inside = false
	light_down()
	unground()


# The ground and the asphalt go back to what the game came with. What stands on them stays.
func unground() -> void:
	for id: int in ribbons:
		if is_instance_valid(ribbons[id][0]):
			ribbons[id][0].material_override = ribbons[id][1]
	ribbons.clear()
	if is_instance_valid(soil):
		if soil_code!=null:
			soil.shader_override = soil_code
		else:
			world.look.country.streets()
	soil = null


func light_down() -> void:
	if not bright:
		return
	bright = false
	turn = 1.
	world.look.last = remember()
	world.director.motes.mesh = before.motes
	var day: Sky3D = world.daylight
	GameSettings.full.erase(day.environment)
	day.environment = shared
	day.camera_attributes = before.eye
	for key: String in before.sun:
		day.sun.set(key,before.sun[key])
	if day.current_time!=before.clock:
		# That was the sun of another hour. Setting the clock again is what makes the sky work out where it stands now.
		var hour: float = day.current_time
		day.current_time = before.clock
		day.current_time = hour
	day.set_process(before.runs[0])
	day.tod.set_process(before.runs[1])
	for lamp in lamps:
		if is_instance_valid(lamp):
			dim(lamp,false)
	skyline(0.)
	GameSettings.grade_exterior(world.game)


func picture(from: Environment) -> Environment:
	var e: Environment = from.duplicate()
	air = ShaderMaterial.new()
	air.shader = preload("res://world/look/air.gdshader")
	air.set_shader_parameter("open_sky",maps[sky_map])
	air.set_shader_parameter("lift",1. if phone else lift)
	var by: String = world.look.by
	var now: Dictionary = HOURS.get(by,{})
	var set_by := 0 if phone else 1
	var tint: Vector3 = now.air[set_by] if now and now.air else Vector3.ONE
	air.set_shader_parameter("sun_colour",sun*now.get("disc",Vector3.ONE) if by!="moon" else Vector3(.018,.020,.022))
	air.set_shader_parameter("stars",1. if by=="moon" else 0.)
	air.set_shader_parameter("phone_power",phone_power)
	air.set_shader_parameter("cast",cast*tint)
	air.set_shader_parameter("under",under*now.under+now.glow[set_by] if now else under)
	air.set_shader_parameter("blaze",now.blaze[set_by] if now.has("blaze") else Vector3.ZERO)
	air.set_shader_parameter("spin",.5 if by=="dawn" else 0.)
	var dome := Sky.new()
	dome.sky_material = air
	dome.radiance_size = Sky.RADIANCE_SIZE_128 if phone else Sky.RADIANCE_SIZE_256
	# It never moves, so filter it once and well.
	dome.process_mode = Sky.PROCESS_MODE_QUALITY
	e.sky = dome
	e.background_mode = Environment.BG_SKY
	e.background_energy_multiplier = 1.
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_color = Color.WHITE
	e.ambient_light_sky_contribution = 1.
	e.ambient_light_energy = 1.
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = exposure
	e.adjustment_enabled = true
	e.adjustment_brightness = 1.
	e.adjustment_contrast = 1.18
	e.adjustment_saturation = saturation
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	e.fog_density = haze[1]
	# Far things take the sky's colour from the light it gives: where that is raised, they take less of it.
	var clear := through if phone else through/lift
	e.fog_aerial_perspective = clear
	e.fog_sky_affect = 0.
	e.fog_light_color = haze[0]
	e.fog_light_energy = .35*(1.-through)/(1.-clear)
	e.fog_sun_scatter = .15
	e.volumetric_fog_enabled = false
	if phone:
		# Light adds up in display space there, so these are the same light written another way.
		e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		e.tonemap_exposure = 1.
		e.adjustment_contrast = 1.06
		e.adjustment_saturation = 1.
		e.fog_light_energy = .62
	if tint!=Vector3.ONE:
		var far := Color(tint.x,tint.y,tint.z)
		e.fog_light_color = haze[0]*far.linear_to_srgb() if phone else haze[0]*far
	e.ssr_enabled = false
	e.ssao_enabled = not phone and world.look.fill==2
	e.ssao_radius = 1.6
	e.ssao_intensity = 2.2
	e.ssao_power = 1.4
	e.ssao_light_affect = .05
	e.ssil_enabled = not phone
	e.ssil_radius = 6.
	e.ssil_intensity = 1.
	e.glow_enabled = not phone
	e.glow_intensity = .35
	e.glow_bloom = 0.
	e.glow_hdr_threshold = 1.1
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	return e


func skyline(day: float) -> void:
	world.look.skyline(day)


# ---- ground

func ground() -> void:
	if not is_instance_valid(world.terrain) or world.terrain.material==soil:
		return
	soil = world.terrain.material
	# Open country may have laid its own ground already, and the place's goes on top of that.
	soil_code = null if "gate_road" in soil.shader_override.code else soil.shader_override
	if soil_code!=null:
		soil.shader_override = earth_shader(soil_code)
	for pair in [["gate_road",way[0]+"_a"],["gate_road_n",way[0]+"_n"],["gate_soil","earth_a"],["gate_soil_n","earth_n"]]:
		soil.set_shader_param(pair[0],maps[pair[1]])
	soil.set_shader_param("gate_area",Vector4(middle.x,middle.y,spread.x,spread.y))
	soil.set_shader_param("gate_half",way[1])
	soil.set_shader_param("gate_wash",wash)
	soil.set_shader_param("gate_burn",burn)
	soil.set_shader_param("gate_cars",way[2])
	soil.set_shader_param("gate_grime",preload("res://world/look/maps/grime.png"))


static func earth_shader(from: Shader) -> Shader:
	var piece := (preload("res://world/look/ground.gdshaderinc") as ShaderInclude).code.split("//---")
	var made := Shader.new()
	made.code = from.code.replace("void vertex() {",piece[0]+"\nvoid vertex() {").replace("	SPECULAR = .28+.20*damp;","	vec3 tx_bare = ALBEDO;\n	SPECULAR = .28+.20*damp;").replace("// Repack final normal",piece[1]+"\n// Repack final normal")
	return made


# Dry grass and small stones where wheels and feet do not go. A few hundred tries a tick.
func dress() -> void:
	if sowing==0:
		rng.seed = 35
		patches.seed = 9
		patches.frequency = .11
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	for k in (140 if not world.sectors.budget.travel else 3000):
		if sowing>=15000:
			break
		sowing += 1
		var from := Vector2(rng.randf_range(sow.position.x,sow.end.x),rng.randf_range(sow.position.y,sow.end.y))
		var edge := smoothstep(way[1]-1.5,way[1]+2.5,absf(from.x))
		# Plants keep to the lee of walls, posts and planters, and to drifts of soil.
		var lee := 0.
		for corner: Vector2 in shelter():
			lee = maxf(lee,smoothstep(5.,1.2,(from-corner).length()))
		var at := middle+from
		var patch := smoothstep(.05,.45,patches.get_noise_2d(at.x,at.y))
		var grassy := rng.randf()<edge*(.05+.75*patch)*.20*lush+lee*.22+.004
		if not grassy and rng.randf()<(.85 if phone else .62):
			continue
		var y: float = world.relief.grade(at.x-world.position.x,at.y-world.position.z)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x,y+6.,at.y),Vector3(at.x,y-.6,at.y)))
		if not hit.is_empty() and not hit.collider is Terrain3D:
			continue
		if not hit.is_empty():
			y = hit.position.y
		if grassy:
			var tall := lerpf(.10,.85,pow(rng.randf(),2.2))*(.5+.5*maxf(patch,lee))
			for card in (2 if phone else 3):
				var turned := Basis(Vector3.UP,rng.randf()*PI).scaled_local(Vector3(tall*rng.randf_range(1.1,1.7),tall*rng.randf_range(.8,1.1),1))
				cards.append(Transform3D(turned,Vector3(at.x+rng.randfn()*.07,y+tall*.44,at.y+rng.randfn()*.07)))
		elif rng.randf()<.12+.88*edge:
			var r := pow(rng.randf(),5.)*.085+.008
			var rolled := Basis.from_euler(Vector3(rng.randf(),rng.randf(),rng.randf())*TAU).scaled_local(Vector3(r,r*rng.randf_range(.5,.8),r*rng.randf_range(.7,1.1)))
			stones.append(Transform3D(rolled,Vector3(at.x,y+r*.2,at.y)))
	if sowing<15000:
		return
	dressed = Node3D.new()
	dressed.name = "GateDressing"
	mounted.add_child(dressed)
	dressed.global_transform = Transform3D.IDENTITY
	scatter("Grass",cards,QuadMesh.new(),skin("sprig"),110.,not phone)
	var gravel := StandardMaterial3D.new()
	gravel.albedo_texture = maps.earth_a
	gravel.albedo_color = Color(.85,.80,.74)
	gravel.uv1_triplanar = true
	gravel.uv1_world_triplanar = true
	gravel.uv1_scale = Vector3.ONE*.9
	gravel.roughness = .95
	# Ambient shade grounds the stones. Their own shadows would cost four passes of triangles.
	scatter("Stones",stones,pebble(),gravel,60.,false)


func scatter(title: String, rows: Array[Transform3D], mesh: Mesh, mat: Material, reach: float, shade: bool) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = rows.size()
	var origin := Transform3D(Basis.IDENTITY,Vector3(middle.x,0,middle.y))
	for i in rows.size():
		batch.set_instance_transform(i,origin.affine_inverse()*rows[i])
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = batch
	node.material_override = mat
	node.visibility_range_end = reach
	node.visibility_range_end_margin = 12.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dressed.add_child(node)
	node.transform = origin
	sparse(node)


# The rows were sown in no order, so the first half of them is an even half.
func sparse(node: MultiMeshInstance3D) -> void:
	if not node.has_meta("reach"):
		node.set_meta("reach",node.visibility_range_end)
	node.visibility_range_end = node.get_meta("reach")*[.55,.8,1.][world.look.fill]
	node.multimesh.visible_instance_count = roundi(node.multimesh.instance_count*[.35,.65,1.][world.look.fill])


# The lower the level, the smaller the map the sun's shadows are drawn on, and its coarse steps show on lit walls
# unless the shadow starts a little further off.
func shade(light: DirectionalLight3D) -> void:
	light.directional_shadow_max_distance = [64.,100.,140.][world.look.fill]
	light.shadow_normal_bias = [2.6,1.5,1.][world.look.fill]*slack
	light.shadow_bias = [.10,.06,.04][world.look.fill]*slack


# The player picked another level, or the machine turned out slow.
func thin() -> void:
	if is_instance_valid(dressed):
		for node in dressed.get_children():
			if node is MultiMeshInstance3D:
				sparse(node)
	if bright and not phone:
		var light: DirectionalLight3D = world.daylight.sun
		var far: float = light.directional_shadow_max_distance
		if not far in [64.,100.,140.]:
			before.sun["directional_shadow_max_distance"] = far	# the settings screen just chose this for everywhere else
		shade(light)
		world.daylight.environment.ssao_enabled = world.look.fill==2


func pebble() -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radius = 1.
	ball.height = 2.
	ball.radial_segments = 7 if not phone else 6
	ball.rings = 4 if not phone else 3
	var parts := ball.get_mesh_arrays()
	var points: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
	var lumps := FastNoiseLite.new()
	lumps.frequency = .9
	for i in points.size():
		points[i] *= 1.+lumps.get_noise_3dv(points[i]*1.3)*.75
	parts[Mesh.ARRAY_VERTEX] = points
	var tool := SurfaceTool.new()
	tool.create_from_arrays(parts)
	tool.deindex()
	tool.generate_normals()
	return tool.commit()
