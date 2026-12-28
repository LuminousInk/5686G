extends RefCounted
## Only verified owner files may enter this isolated scene. Original clip resources
## stay untouched. An adapter can add its own library to the returned player.

const RECEIPT := "res://tests/mutant_lab/roster.json"

var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RECEIPT))
var directory := OS.get_environment("MUTANT_LAB_DIR").simplify_path()
var problem := ""


func _checked(path: String) -> bool:
	var filename := directory.path_join(path)
	if not FileAccess.file_exists(filename):
		problem = "Missing %s. Run prepare.py with all three PBR Uniforms archives." % path
		return false
	if FileAccess.get_sha256(filename) != catalog.files[path]:
		problem = "Source mismatch for %s. Use a fresh staging directory." % path
		return false
	return true


func _sources(key: String) -> bool:
	if not catalog.actors.has(key):
		problem = "Unknown uniform %s." % key
		return false
	if not directory.is_absolute_path():
		problem = "Set MUTANT_LAB_DIR to the absolute path prepared by prepare.py."
		return false
	for path: String in catalog.files:
		if path.begins_with("textures/") or path in [key + ".gltf", key + ".bin"]:
			if not _checked(path):
				return false
	return true


func load_actor(key: String) -> Node3D:
	problem = ""
	if not _sources(key):
		return null
	var doc := GLTFDocument.new()
	var data := GLTFState.new()
	var status := doc.append_from_file(directory.path_join(key + ".gltf"), data)
	if status != OK:
		problem = "Godot glTF import failed for %s (%s)." % [key, error_string(status)]
		return null
	var model := doc.generate_scene(data, 30.0, false, false) as Node3D
	if not model or not _valid(model, catalog.actors[key]):
		if model:
			model.free()
		problem = "%s failed native mesh, skin or clip checks." % key
		return null
	# The Godot body faces -Z. The model faces +Z. Rotate exactly once here.
	var visual := Node3D.new()
	visual.name = "VisualRoot"
	visual.rotation.y = PI
	visual.add_child(model)
	return visual


func _valid(model: Node3D, row: Dictionary) -> bool:
	var skins := model.find_children("*", "Skeleton3D", true, false)
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if skins.size() != 1 or meshes.size() != 1 or players.size() != 1:
		return false
	var skeleton: Skeleton3D = skins[0]
	var costume: MeshInstance3D = meshes[0]
	var player: AnimationPlayer = players[0]
	if skeleton.get_bone_count() != 20 or skeleton.get_bone_name(0) != row.root:
		return false
	if not costume.skin or costume.skin.get_bind_count() != 20:
		return false
	if costume.get_node_or_null(costume.skeleton) != skeleton:
		return false
	if not costume.mesh or costume.mesh.get_surface_count() != int(row.surfaces):
		return false
	for name: String in ["Watch", "March"]:
		if not player.has_animation(name):
			return false
		var clip := player.get_animation(name)
		if clip.get_track_count() != 40 or not is_equal_approx(clip.length, 4.0 if name == "Watch" else 1.2):
			return false
	return true
