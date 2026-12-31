extends RefCounted

# This optional pack contains only meter-aligned PackedScenes and the
# four verified 8603000671 transfers. Never replace project resources.
const PACK := "LoneStarNorth.pck"
const DIGEST := "62bca7bc25b46f4532363a8851992c98f0de9b813ecb1fd90a1c13334c3bc014"
const BUILD02_DIGEST := "6ec5bd498c05705854a3c7bb6e9531aee28906fcda0f0cbd0ddeac05416c1a82"
const LEGACY_DIGEST := "46d48123ae93a99460d443095cf936369574b47ed5cd72a1d49ca5af30ce0a42"
const ROOT := "res://archive/north_route/"
# A non-replacing pack mount can leave an already occupied path in place.
# Check the baked root against the build 03 selection before publishing it.
# tools/north/parts.json is outside the shipped project. The source test
# compares this compact index with every part in that recipe.
const NODES := {
	"9530604898":{"glasshouse":280,"tractor":94,"fence_bad":13,"fence_bent":12,"fence":8,"garden":25,
		"vine":23,"fruit":24,"pumpkin":22,"shovel":20,"hoe":19,"table_wood":4,"till":2},
	"17074785847":{"diner_pier":810},
	"7730892469":{"walkup":316,"rubble":201,"brick_pile":187,"wall_rubble":57,"lamp":35,"tin_van":437,
		"dumpster":32,"truck_red":251,"red_wagon":408,"wood":476,"workbench":480,"lot_b":428},
	"13991147764":{"rocket":2,"pump":5,"bench":60,"drinks":787,"car":233,"pickup":238},
	"8581118227":{"liner":12,"liner_b":24,"wing":5,"wing_b":36,"back":17,"fin":30},
	"8603984443":{"tower":3,"tower_b":5,"tower_down":0},
	"8596329272":{"billboard":47},
	"7908741502":{"apc":31,"battle":18},
	"18250257707":{"army":21,"bowser":32,"pressure":29,"storage":26},
	"9492830542":{"tire_wall":2,"starter":5},
	"9528430690":{"stop":5,"jersey":10,"broken":19,"rail":6,"rail_end":7,"rail_bent":1,"rail_short":2},
	"13206239330":{"cargo":34,"case":73},
	"10492677716":{"desk":48,"seat":13},
	"13337984511":{"phone":26,"cans":20,"cup":45,"crate_beer":16,"fan":55,"coffeepot":47},
	"9484483417":{"sleep":0,"shelter":40},
	"8612743191":{"lift":22},
	"8642648636":{"litter":55,"traffic":32,"rr":12,"stop_sign":1,"right":21},
	"8628629385":{"gate_damaged":45,"chain":15,"chain_b":39,"chain_end":6,"wall_end":0},
	"8605675662":{"oak":32,"old":20,"twig":11,"tall":8,"bent":5,"thin":2},
	"11574854937":{"rail_tank":128,"signal":85},
	"8837697132":{"hauler":102},
	"8046087880":{"blue_hearse":17},
	"8603000671":{"five":5,"worn":22,"thin_base":34,"cap":64},
	"14081044642":{"toolrack":1},
	"14090992432":{"toolslot":6},
	"13211718275":{"kit_wall":508,"kit_corner":516,"return_line":187,"sluice_leaf":24,
		"louvre":208,"sandbag":489,"standpipe":493,"shank":497},
	"9535850099":{"top_deck":32,"pier":43},
	"11458749405":{"dinghy":188,"valve_hatch":86,"control":51},
	"10025186043":{"monitor":0},
}
static var checked := false
static var country: Texture2D
static var recovery_sites := false
static var inspection_sites := false


static func mount() -> bool:
	if checked:
		return country!=null
	checked = true
	var dir := OS.get_environment("LONESTAR_MODELS")
	if dir.is_empty():
		if OS.has_feature("editor"):
			return false
		dir = OS.get_executable_path().get_base_dir()
	var file := dir.path_join(PACK)
	if not FileAccess.file_exists(file):
		return false
	var digest := FileAccess.get_sha256(file)
	if digest not in [DIGEST,BUILD02_DIGEST,LEGACY_DIGEST] or not ProjectSettings.load_resource_pack(file,false):
		push_warning("Unrecognized north road pack. Retaining the project roads and stops.")
		return false
	var image := Image.new()
	var bytes := FileAccess.get_file_as_bytes(ROOT+"country.png")
	if image.load_png_from_buffer(bytes)!=OK or image.get_size()!=Vector2i(2048,1280):
		push_warning("Invalid countryside deck")
		return false
	image.generate_mipmaps()
	country = ImageTexture.create_from_image(image)
	country.set_meta("road_source","country")
	country.set_meta("asset_id","8603000671")
	# Keep the complete earlier routes. New inspection sites require the exact new pack.
	recovery_sites = digest in [DIGEST,BUILD02_DIGEST]
	inspection_sites = digest==DIGEST
	return true


static func path(key: String) -> String:
	return ROOT+key+".scn"


static func collision(key: String) -> String:
	if key in ["cargo","case"]:
		return "hull"
	if key in ["garden","vine","fruit","pumpkin","shovel","hoe","phone","cup","crate_beer","fan","coffeepot","sleep"]:
		return "none"
	return "surface"


static func matches_part(key: String, scene: PackedScene) -> bool:
	if not scene or not scene.can_instantiate():
		return false
	# Inspect the scene state once per load, without instantiating another model.
	var state := scene.get_state()
	if state.get_node_name(0)!=StringName(key):
		return false
	var fields := {}
	for i in state.get_node_property_count(0):
		var prop := String(state.get_node_property_name(0,i))
		if prop.begins_with("metadata/"):
			fields[prop.trim_prefix("metadata/")] = state.get_node_property_value(0,i)
	if fields.get("part")!=key or not fields.get("bounds") is AABB or not fields.get("source_node") is int:
		return false
	if not fields.get("triangles") is int or fields.triangles<1:
		return false
	var selection: Dictionary = NODES.get(fields.get("asset_id"),{})
	if not selection.has(key) or selection[key]!=fields.source_node:
		return false
	var hit := collision(key)
	return fields.get("collision")==hit and has_geometry(state,hit,fields.triangles)


static func has_geometry(state: SceneState, hit: String, triangles: int = 0) -> bool:
	if state.get_node_type(0)!=(&"Node3D" if hit=="none" else &"StaticBody3D"):
		return false
	# The bake emits ./PartN and, for solid roles, ./Contact. Reject a
	# render-only pier before it can replace a live abutment's collider.
	var meshes := 0
	var shapes := 0
	for i in range(1,state.get_node_count()):
		if state.get_node_path(i,true)!=^".":
			return false
		var properties := {}
		for j in state.get_node_property_count(i):
			properties[state.get_node_property_name(i,j)] = state.get_node_property_value(i,j)
		if state.get_node_type(i)==&"MeshInstance3D":
			var mesh := properties.get(&"mesh") as ArrayMesh
			if not mesh or mesh.get_surface_count()==0:
				return false
			meshes += 1
		elif state.get_node_type(i)==&"CollisionShape3D":
			var shape = properties.get(&"shape")
			if properties.get(&"disabled",false):
				return false
			if hit=="surface" and (not shape is ConcavePolygonShape3D or not shape.backface_collision
					or shape.get_faces().size()!=triangles*3 or triangles==0):
				return false
			if hit=="hull" and (not shape is ConvexPolygonShape3D or shape.points.size()<4):
				return false
			shapes += 1
		else:
			return false
	return meshes>0 and shapes==int(hit!="none")


static func bind_visual(mesh: GeometryInstance3D, source: Node3D, key: String, ids: PackedStringArray) -> void:
	mesh.set_meta("placement_ids",ids)
	mesh.set_meta("asset_id",source.get_meta("asset_id"))
	mesh.set_meta("source_node",source.get_meta("source_node"))
	mesh.set_meta("mesh_path",path(key))


# All access is on the main thread. A site owns one reference per distinct
# part until it leaves range. Share one threaded import across nearby sites.
static var users := {}


static func retain(key: String) -> bool:
	if users.has(key):
		users[key].count += 1
		return true
	# Godot 4.6 headless dummy renderer is not thread-safe (godotengine/godot#121949).
	# Keep graphical clients on the original threaded request path.
	if DisplayServer.get_name()=="headless":
		var scene := ResourceLoader.load(path(key),"PackedScene") as PackedScene
		if not scene or (inspection_sites and not matches_part(key,scene)):
			push_warning("Missing or mismatched north route part "+key)
			return false
		users[key] = {"count":1,"scene":scene,"fetched":true}
		return true
	if ResourceLoader.load_threaded_request(path(key),"PackedScene")!=OK:
		push_warning("Missing north route part "+key)
		return false
	users[key] = {"count":1,"scene":null,"fetched":false}
	return true


static func read(key: String, wait: bool) -> PackedScene:
	if not users.has(key):
		return null
	var entry: Dictionary = users[key]
	if not entry.fetched:
		if not wait and ResourceLoader.load_threaded_get_status(path(key))==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return null
		entry.scene = ResourceLoader.load_threaded_get(path(key)) as PackedScene
		if inspection_sites and not matches_part(key,entry.scene):
			push_warning("Missing or mismatched north route part "+key)
			entry.scene = null
		entry.fetched = true
	return entry.scene


# Observe the same result read() saw. A second status poll could already
# say LOADED by the time the caller receives a pending result.
static func failed(key: String) -> bool:
	return not users.has(key) or (users[key].fetched and not users[key].scene)


static func release(key: String) -> void:
	if not users.has(key):
		return
	var entry: Dictionary = users[key]
	entry.count -= 1
	if entry.count>0:
		return
	# A fast-travel interruption must still balance the outstanding request.
	if not entry.fetched:
		ResourceLoader.load_threaded_get(path(key))
	users.erase(key)
