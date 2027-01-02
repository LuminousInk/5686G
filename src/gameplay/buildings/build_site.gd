class_name BuildSite
extends RefCounted

# Puts a finished building on its plot. Each faction's file knows how to put up its own two or three.
const Landscape = preload("res://private_preview/owner_landscape_resources.gd")
const MAKERS := {
	"war_rig_garage":preload("res://gameplay/buildings/chrome.gd"),"scrap_shelter":preload("res://gameplay/buildings/chrome.gd"),
	"power_armour_works":preload("res://gameplay/buildings/brotherhood.gd"),"knights_barracks":preload("res://gameplay/buildings/brotherhood.gd"),
	"energy_works":preload("res://gameplay/buildings/ordo.gd"),"turret_control":preload("res://gameplay/buildings/ordo.gd"),
	"trading_post":preload("res://gameplay/buildings/ledger.gd"),"mercenary_quarters":preload("res://gameplay/buildings/ledger.gd"),
	"ranger_station":preload("res://gameplay/buildings/rangers.gd"),"mess_hall":preload("res://gameplay/buildings/rangers.gd"),
	"water_purifier":preload("res://gameplay/buildings/eden.gd"),"hydroponics":preload("res://gameplay/buildings/eden.gd"),
	"field_hospital":preload("res://gameplay/buildings/rose.gd"),"chapel":preload("res://gameplay/buildings/rose.gd"),
	"robot_works":preload("res://gameplay/buildings/wattz.gd"),
	"salvage_yard":preload("res://gameplay/buildings/yard.gd"),"repair_shop":preload("res://gameplay/buildings/yard.gd"),
	"bunkhouse":preload("res://gameplay/buildings/yard_homes.gd"),"powerhouse":preload("res://gameplay/buildings/yard_homes.gd"),
	"cinder_foundry":preload("res://gameplay/buildings/halls_iron.gd"),"long_odds":preload("res://gameplay/buildings/halls_iron.gd"),
	"ranger_arsenal":preload("res://gameplay/buildings/halls_law.gd"),
	"biodome":preload("res://gameplay/buildings/halls_grace.gd"),"ashen_cathedral":preload("res://gameplay/buildings/halls_grace.gd"),
	"wattz_showroom":preload("res://gameplay/buildings/corner_shops.gd"),"tyre_works":preload("res://gameplay/buildings/corner_shops.gd"),
	"dining_car":preload("res://gameplay/buildings/corner_shops.gd")}
# The yard's own photographed brick when it is there.
const SCAN := "res://archive/yardlook/brick_%s.webp"
const SURFACES := "res://rendering/materials/%s.png"
const MAPS := {"color":"_c","normal":"_n","orm":"_orm"}
# Each corner also carries the size of its flat face, for worn edges.
const CORNERS := Mesh.ARRAY_CUSTOM_RG_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
static var plans := {}
static var coats := {}


# The merged meshes, blocks and lamps of one tier. Built once, then shared.
static func plan(spec: Dictionary, faction: Dictionary, tier: int) -> Dictionary:
	var id: String = spec.id
	var key := "%s_%d" % [id,tier]
	if not plans.has(key):
		var kit := BuildWorks.new(faction,id,tier)
		MAKERS[id].call(id,kit,tier)
		plans[key] = {"meshes":kit.meshes(spec.faction,faction),"solids":kit.solids,"lamps":kit.lamps}
	return plans[key]


static func add(mesh: ArrayMesh, chunk: BuildKit.Chunk, paint: Material) -> void:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = chunk.pos
	data[Mesh.ARRAY_NORMAL] = chunk.nor
	data[Mesh.ARRAY_TEX_UV] = chunk.uv
	data[Mesh.ARRAY_TEX_UV2] = chunk.uv2
	data[Mesh.ARRAY_COLOR] = chunk.col
	data[Mesh.ARRAY_INDEX] = chunk.order
	data[Mesh.ARRAY_CUSTOM0] = chunk.pad()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},CORNERS)
	mesh.surface_set_material(mesh.get_surface_count()-1,paint)


static func _scan(channel: String) -> Texture2D:
	var path := SCAN % channel
	return Landscape.load_texture(path) if Landscape.has_texture(path) else null


# Empty atlas views and import placeholders can report nonzero dimensions.
# Inspect the backing texture once, without reading pixels back from the GPU.
static func _usable(map: Texture2D) -> bool:
	while map is AtlasTexture:
		map = map.atlas
	return map != null and not map is PlaceholderTexture2D and map.get_width()>0 and map.get_height()>0


# A photographed wall has a different repeat and mortar pattern. Only select
# it when all three maps resolve, so the relief and joints stay registered.
static func solid_coat(brick_source: Callable) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://gameplay/buildings/building.gdshader")
	var photo := {}
	for channel in MAPS:
		var map := brick_source.call(channel) as Texture2D
		if not _usable(map):
			photo.clear()
			break
		photo[channel] = map
	paint.set_shader_parameter("photo_brick",not photo.is_empty())
	for row in [["iron","iron"],["brick","brick"],["stone","concrete"]]:
		for channel in MAPS:
			var use_photo: bool = row[0]=="brick" and not photo.is_empty()
			var source: Texture2D = photo[channel] if use_photo else load(SURFACES % (row[1]+"_"+channel))
			paint.set_shader_parameter(row[0]+MAPS[channel],source)
	return paint


static func coat(kind: String, id: String, faction: Dictionary) -> Material:
	var key: String = kind+id if kind=="mark" else kind
	if coats.has(key):
		return coats[key]
	var paint: Material
	if kind=="solid":
		paint = solid_coat(_scan)
	else:
		paint = StandardMaterial3D.new()
		if kind=="glass":
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			paint.albedo_color = Color(.62,.74,.70,.26)
			paint.roughness = .12
			paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		else:
			paint.albedo_texture = PlotBuild.flag(id,faction)
			paint.albedo_color = Color(.8,.78,.74)
			paint.roughness = .85
	coats[key] = paint
	return paint


# Every visible part, earliest first. Blocks go straight on the plot, so walkers and raiders read them.
static func raise(body: StaticBody3D, spec: Dictionary, faction: Dictionary, tier: int) -> Array:
	var made := plan(spec,faction,tier)
	var parts := []
	var spots: Array = made.meshes.keys()
	spots.sort()
	for spot in spots:
		var view := MeshInstance3D.new()
		view.mesh = made.meshes[spot]
		view.layers |= Visuals.BOUNCED
		view.set_meta("tier",spot[0])
		body.add_child(view)
		parts.append(view)
	for row in made.solids:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = row[1]
		shape.transform = row[0]
		body.add_child(shape)
	for row in made.lamps:
		var lamp := OmniLight3D.new()
		lamp.position = row[0]
		lamp.light_color = row[1]
		lamp.light_energy = row[2]
		lamp.omni_range = row[3]
		lamp.light_specular = .3
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 28
		lamp.distance_fade_length = 8
		body.add_child(lamp)
	return parts
