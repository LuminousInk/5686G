class_name YardPlants
extends RefCounted

# Dry bunchgrass, low brush and stones about the yard, from photographed CC0 plants. Whole plants close by,
# crossed cards further off, in cells so that only what is near and in view is ever drawn.
const Landscape = preload("res://private_preview/owner_landscape_resources.gd")
const ROOT := "res://archive/yardlook/"
const CELL := 18.0
const NEAR := 26.0
const FAR := 95.0
# Model, node, metres tall as supplied, and share of the draw.
const GRASS := ["grass_medium_02_a","grass_medium_02_c"]
const BRUSH := ["wild_rooibos_bush_c","wild_rooibos_bush_d","wild_rooibos_bush_e"]
const STONES := ["namaqualand_stones_01_b","namaqualand_stones_01_d"]


static func ready() -> bool:
	for id in ["grass_medium_02","wild_rooibos_bush","namaqualand_stones_01"]:
		if not Landscape.has_scene(ROOT+id+"/"+id+".gltf"):
			return false
	return Landscape.has_texture(ROOT+"scrub_cards.webp")


static func meshes(id: String, names: Array) -> Array[Mesh]:
	var found: Array[Mesh] = []
	var stock := Landscape.load_scene(ROOT+id+"/"+id+".gltf").instantiate()
	for part in names:
		var node := stock.find_child(part,true,false) as MeshInstance3D
		found.append(node.mesh)
	stock.free()
	return found


static func dry(mesh: Mesh, tint: Color) -> Material:
	var paint := (mesh.surface_get_material(0) as BaseMaterial3D).duplicate() as BaseMaterial3D
	paint.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.albedo_color = tint
	paint.roughness = .95
	paint.metallic_specular = .12
	return paint


# Thin leaves let light through, and a scan's own hollows are too deep for a bush this small.
static func leafy(paint: BaseMaterial3D) -> void:
	paint.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	paint.metallic = 0.0
	paint.normal_enabled = false
	paint.ao_enabled = false
	paint.backlight_enabled = true
	paint.backlight = Color(.42,.38,.24)
	paint.emission_enabled = true
	paint.emission_texture = paint.albedo_texture
	paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	paint.emission = Color(.85,.76,.48)
	paint.emission_energy_multiplier = .30


# `taken` holds the metre squares with rail in them; `boxes` the footprints weeds like to grow against.
static func grow(root: Node3D, taken: Dictionary, blocked: Callable, boxes: Array, building := Callable()) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 5686
	var clump := FastNoiseLite.new()
	clump.seed = 9
	clump.frequency = .045
	var spots := [[],[],[]]
	for box in boxes:
		# Weeds in the lee, where feet and wheels never go.
		for i in 9:
			var edge := Vector2(dice.randf_range(-1,1),1 if dice.randf()<.5 else -1)
			if dice.randf()<.35:
				edge = Vector2(edge.y,edge.x)
			var at: Vector2 = box[0]+(edge*(box[1]+Vector2.ONE*dice.randf_range(.08,.5))).rotated(box[2])
			spots[0 if dice.randf()<.8 else 1].append([at,dice.randf_range(.7,1.3)])
	for square: Vector2i in taken:
		if dice.randf()<.10 and Vector2(square).length()>14:
			spots[0].append([Vector2(square)+Vector2(dice.randf_range(-1.2,2.2),dice.randf_range(-1.2,2.2)),dice.randf_range(.5,1.1)])
	var tries := 0
	while spots[1].size()<330 and tries<9000:
		tries += 1
		var at := Vector2(dice.randf_range(-88,88),dice.randf_range(-80,88))
		if at.length()<19 or clump.get_noise_2dv(at)<dice.randf_range(-.2,.32) or blocked.call(at):
			continue
		spots[1].append([at,dice.randf_range(.8,1.9)])
		# Grass gathers round the foot of a bush.
		for i in dice.randi_range(1,4):
			spots[0].append([at+Vector2(dice.randfn(0,.8),dice.randfn(0,.8)),dice.randf_range(.7,1.5)])
	# Loose tufts on the open flats, thickest where the brush is.
	for i in 5200:
		var at := Vector2(dice.randf_range(-92,92),dice.randf_range(-84,92))
		if at.length()>24 and clump.get_noise_2dv(at)>dice.randf_range(-.3,.35) and not blocked.call(at):
			spots[0].append([at,dice.randf_range(.5,1.3)])
	for i in 520:
		var at := Vector2(dice.randf_range(-62,62),dice.randf_range(-46,62))
		if at.length()>11:
			spots[2].append([at,dice.randf_range(.5,1.8)*(2.4 if dice.randf()<.06 else 1.0)])
	if building.is_valid():
		for i in spots.size():
			spots[i] = spots[i].filter(func(spot): return not building.call(spot[0],1.6 if i==1 else .6))
	scatter(root,"Bunchgrass",meshes("grass_medium_02",GRASS),spots[0],1.75,Color(1.75,1.5,1.05),34,dice)
	scatter(root,"Stones",meshes("namaqualand_stones_01",STONES),spots[2],1.6,Color(1.0,.93,.82),30,dice)
	# The creosote and prickly pear out of the newer set take the place of this brush where they are installed.
	if not YardWilds.ready():
		scatter(root,"Sage",meshes("wild_rooibos_bush",BRUSH),spots[1],2.0,Color(2.3,2.0,1.45),NEAR,dice)
		cards(root,spots[1],dice)


static func scatter(root: Node3D, label: String, kinds: Array[Mesh], spots: Array, size: float, tint: Color, reach: float, dice: RandomNumberGenerator) -> void:
	var cells := {}
	for spot in spots:
		var kind := dice.randi()%kinds.size()
		var key := Vector3i(floori(spot[0].x/CELL),kind,floori(spot[0].y/CELL))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(spot)
	var paints := kinds.map(func(mesh): return dry(mesh,tint))
	if label=="Sage":
		paints.map(leafy)
	for key: Vector3i in cells:
		var rows: Array = cells[key]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = kinds[key.y]
		batch.instance_count = rows.size()
		var middle := Vector3((key.x+.5)*CELL,0,(key.z+.5)*CELL)
		var box: AABB = batch.mesh.get_aabb()
		var lift := -box.position.y-.015
		var feet := PackedVector2Array()
		for row in rows:
			feet.append(row[0])
		var foot := Vector3(box.get_center().x,0,box.get_center().z)
		for i in rows.size():
			var grown: float = rows[i][1]*size
			var turn := Basis(Vector3.UP,dice.randf()*TAU).scaled(Vector3(1,dice.randf_range(.8,1.2),1)*grown)
			batch.set_instance_transform(i,Transform3D(turn,Vector3(rows[i][0].x,lift*grown,rows[i][0].y)-middle-turn*foot))
		var view := MultiMeshInstance3D.new()
		view.name = label
		view.set_meta("feet",feet)
		view.multimesh = batch
		view.material_override = paints[key.y]
		view.position = middle
		view.layers |= Visuals.BOUNCED
		view.visibility_range_end = reach
		view.visibility_range_end_margin = 2
		view.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if label!="Sage":
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(view)


# The same bushes at a distance.
static func cards(root: Node3D, spots: Array, dice: RandomNumberGenerator) -> void:
	var cells := {}
	for spot in spots:
		var key := Vector2i(floori(spot[0].x/CELL),floori(spot[0].y/CELL))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(spot)
	for key: Vector2i in cells:
		var middle := Vector3((key.x+.5)*CELL,0,(key.y+.5)*CELL)
		var rows := []
		for spot in cells[key]:
			rows.append([Vector3(spot[0].x,-.03,spot[0].y)-middle,1.35*spot[1],dice.randi()%6,dice.randf()])
		var view := YardFar.stand(rows,dice)
		view.name = "SageCards"
		view.position = middle
		view.visibility_range_begin = NEAR
		view.visibility_range_begin_margin = 2
		root.add_child(view)
