extends RefCounted
# Exact owner-private previously shipped imported hand/wrist presentation.
# No raw reconstruction: original scene paths, material maps, MIT/NOTICE remain byte-identical.
const PACK := "res://owner_preview/viewmodel/handcraft-wrist-r024.pck"
const SHA := "f2117b0009f1dbed181e80f4b5fcbe8640f037ed793becbfa08b12baa3a63021"
const HAND := "res://archive/viewmodel/handcraft_preview.glb"
const WRIST := "res://archive/viewmodel/wrist_unit.gltf"
const MEMBERS := {
	"res://.godot/imported/handcraft_preview.glb-1d093aebd8cd376d7e923ae5a6ac8d0b.scn":"e4ac824009c31f93309c1d6e8dd389e10dcfad9fdb97f450309799b8219f6814",
	"res://.godot/imported/wrist_unit.gltf-26ee01d1ed7d1a5c0eb28b26d3900e3e.scn":"63f9f70705bda07ef533ed3ce0e7fe393a0fa81b33d52d58541747b1b474480c",
	"res://.godot/imported/wrist_unit_color.png-e3ffb7e728dded86fb7aa095084f29de.etc2.ctex":"66f8210e680d975a652a41d80c92ee482290217ab410470683289b2eb2286d88",
	"res://.godot/imported/wrist_unit_normal.png-f70aad97de875598c73649d785f23033.etc2.ctex":"ac5428b1f04a187f041d4b0849c794d54762b32a048ef9ab07cc38c143319ba0",
	"res://.godot/imported/wrist_unit_orm.png-d54cb69cefc23a48fa6c4428405d1b7e.etc2.ctex":"75e92534c07dbd3ebaf8d18d3d73efaef4a6eadd1f9e2efed094bedd4204ba95",
	"res://archive/viewmodel/Handcraft-LICENSE.txt":"1e6715c67bb5ccf2e0e5d28ed8f1d2877ab07d1fe1ce365f55a698c211521e11",
	"res://archive/viewmodel/Handcraft-NOTICE.txt":"e98394f31244016764173c52fd27867d884e6a22e7d11bfa92f4970137937484",
	"res://archive/viewmodel/handcraft_preview.glb.import":"c066f6e0f6ac7cc1388fe95c625396edc347698d51156363f8c2e4b53cde4aec",
	"res://archive/viewmodel/wrist_unit.gltf.import":"61d393fe62d3011a90c99fc9da12b213621d41f12a858aaf280c1322299e6888",
	"res://archive/viewmodel/wrist_unit_color.png.import":"649aa05b08d6e8479d6e0cae7d453496a013cefa3468be5d2a10c67983b6290e",
	"res://archive/viewmodel/wrist_unit_normal.png.import":"2098792fa8bc0adae08f21785e9124257c2205051aee56151f63e25246f7dcd6",
	"res://archive/viewmodel/wrist_unit_orm.png.import":"5a2fb0210582a1fb16f077ea14deb668a906ea397e9e1755444cadb425bec73b",
}
const TEXTURES := {
	"uid://bs71yvfat5hg1":"res://archive/viewmodel/wrist_unit_color.png",
	"uid://ds8pgc3dvspt3":"res://archive/viewmodel/wrist_unit_normal.png",
	"uid://cwtdbqtn3fdkg":"res://archive/viewmodel/wrist_unit_orm.png",
}
static var checked := false
static var loaded := false
static var textures: Array[Texture2D] = []

static func requested() -> bool:
	return OS.get_environment("LONESTAR_PRIVATE_HANDCRAFT_WRIST")=="1"


static func mount() -> bool:
	if not requested():return false
	if checked:return loaded
	checked = true
	# Explicit owner-only selection; source editor supports both native
	# graphical and headless private validation. Export owner feature remains
	# supported only with the same explicit private selection.
	if not (OS.has_feature("editor") or OS.has_feature("owner_preview")):return false
	var version := Engine.get_version_info()
	if int(version.get("major",-1))!=4 or int(version.get("minor",-1))!=6 or int(version.get("patch",-1))!=3 or not str(version.get("hash","")).begins_with("7d41c59c4"):return false
	if FileAccess.file_exists(HAND) or FileAccess.file_exists(WRIST) or ResourceLoader.exists(HAND) or ResourceLoader.exists(WRIST):return false
	if not FileAccess.file_exists(PACK) or FileAccess.get_sha256(PACK)!=SHA:return false
	# No shadowing existing resources, even if their original remap is currently unavailable.
	for path: String in MEMBERS:
		if FileAccess.file_exists(path) and FileAccess.get_sha256(path)!=MEMBERS[path]:return false
	for key: String in TEXTURES:
		var id := ResourceUID.text_to_id(key)
		if id==ResourceUID.INVALID_ID or (ResourceUID.has_id(id) and ResourceUID.get_id_path(id)!=TEXTURES[key]):return false
	if not ProjectSettings.load_resource_pack(PACK,false):return false
	for path: String in MEMBERS:
		if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=MEMBERS[path]:return false
	for key: String in TEXTURES:
		var id := ResourceUID.text_to_id(key)
		var path: String = TEXTURES[key]
		if not ResourceUID.has_id(id):ResourceUID.add_id(id,path)
		var texture := ResourceLoader.load(path) as Texture2D
		if not texture or texture.resource_path!=path or texture.get_width()!=1024 or texture.get_height()!=1024:return false
		textures.append(texture)
	loaded = ResourceLoader.exists(HAND,"PackedScene") and ResourceLoader.exists(WRIST,"PackedScene")
	print("PRIVATE_HANDCRAFT_WRIST_PACK ", "PASS" if loaded else "HOLD")
	return loaded

# The actual current session must have used the exact original mount. This
# gate is called before the current world is made playable; a closed wrist
# is expected to be hidden at setup, not missing. Never demand held-gun
# hand geometry (ordinary stock view can legitimately use its older rig).
static func live(game) -> bool:
	if not requested():return true
	if not loaded or not is_instance_valid(game):return false
	var wrist = game.get("wrist")
	if not is_instance_valid(wrist) or not is_instance_valid(wrist.unit) or wrist.unit.scene_file_path!=WRIST or not is_instance_valid(wrist.hands) or not is_instance_valid(wrist.hands.rig) or wrist.hands.rig.get_bone_count()!=34:return false
	if not is_instance_valid(game.player) or not is_instance_valid(game.player.camera) or not game.player.camera.is_ancestor_of(wrist) or not wrist.is_ancestor_of(wrist.unit):return false
	var hand_scene := false
	for child in wrist.hands.get_children():
		if child is Node3D and child.scene_file_path==HAND and child.is_ancestor_of(wrist.hands.rig):hand_scene=true
	if not hand_scene:return false
	var meshes := 0
	var faces := 0
	var actual_maps := {}
	for mesh: MeshInstance3D in wrist.unit.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh==null:continue
		meshes+=1
		faces+=mesh.mesh.get_faces().size()
		for n in mesh.mesh.get_surface_count():
			var mat:=mesh.get_active_material(n)
			if mat is BaseMaterial3D:
				for property in ["albedo_texture","normal_texture","metallic_texture","roughness_texture","ao_texture"]:
					var tex:Texture2D=mat.get(property)
					if tex and TEXTURES.values().has(tex.resource_path):
						if tex.get_width()!=1024 or tex.get_height()!=1024 or not textures.has(tex):return false
						actual_maps[tex.resource_path]=true
	if meshes!=10 or faces!=177288 or actual_maps.size()!=TEXTURES.size():return false
	if not is_instance_valid(wrist.tube) or not is_instance_valid(wrist.page) or wrist.page.game!=game or not is_instance_valid(wrist.glass):return false
	print("PRIVATE_HANDCRAFT_WRIST_CURRENT_LIVE meshes=",meshes," triangles=",faces/3," maps=",actual_maps.keys()," bones=",wrist.hands.rig.get_bone_count())
	return true
