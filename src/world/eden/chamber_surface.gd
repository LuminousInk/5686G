extends RefCounted

# Borrow actual cast concrete, tread plate and worn enamel from the
# owner's bunker and signal house. Work on this shell's mesh instances
# only. The packed resources, UV2, lighting and contact remain untouched.
const WALL := "BunExtCorOut01:1"
const PAINT := "Building:14"
const GRIP := "Building:16"
const SLAB := "Building:4"
const OXIDE := "Building:17"
const FINISH := {
	"wall":[WALL,3.69,"d0ccc3",.84,.0],
	"deck":[SLAB,3.72,"a8a39b",.84,.0],
	"rib":[PAINT,2.93,"709499",.55,.16],
	"gate":[PAINT,2.3,"75969b",.48,.18],
	"tread":[GRIP,1.1,"827c70",.6,.25],
	"band":[PAINT,1.69,"f4a956",.68,.13],
	"soffit":[OXIDE,3.34,"a19a8b",.78,.19]
}


static func collect(provider: PackedScene, materials: Dictionary) -> void:
	var model := provider.instantiate()
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",false,false):
		for i in part.mesh.get_surface_count():
			var surface := part.get_active_material(i) as StandardMaterial3D
			if surface and surface.albedo_texture:
				materials[surface.resource_name] = surface
	model.free()


static func palette(sources: Dictionary) -> Dictionary:
	var stock := {}
	for key in ["kit_wall","signal"]:
		if not sources.has(key):
			return {}
		collect(sources[key],stock)
	var result := {}
	for kind: String in FINISH:
		var spec: Array = FINISH[kind]
		if not stock.has(spec[0]):
			return {}
		var finish := stock[spec[0]].duplicate(false) as StandardMaterial3D
		finish.uv1_triplanar = true
		finish.uv1_world_triplanar = true
		finish.uv1_triplanar_sharpness = 5.
		finish.uv1_scale = Vector3.ONE/spec[1]
		finish.albedo_color = Color(spec[2])
		finish.roughness = spec[3]
		finish.metallic = spec[4]
		result[kind] = finish
	return result


static func apply(shell: Node3D, gate: MeshInstance3D, sources: Dictionary) -> void:
	var kit := palette(sources)
	if kit.is_empty():
		return
	for part: MeshInstance3D in shell.find_children("*","MeshInstance3D",true,false):
		if not part.mesh is BoxMesh or part.material_override or part.get_surface_override_material(0):
			continue
		var key: String = part.get_parent().name if part.name==&"Panel" else part.name
		if key.begins_with("Strip") or key=="Beacon":
			continue
		var face := "rib"
		if key in ["LeftWall","RightWall","Rear","LeftFace","RightFace","Lintel"]:
			face = "wall"
		elif key=="Foundation":
			face = "deck"
		elif key=="Deck":
			face = "soffit"
		elif key=="EntryRamp":
			face = "tread"
		elif key.ends_with("Band") or key.ends_with("Lane") or key.ends_with("Plinth") or key.ends_with("Curb"):
			face = "band"
		part.set_surface_override_material(0,kit[face])
	if gate:
		# The resolver puts the shared fallback on the instance. Replace
		# only this plate's override, never that shared material.
		gate.material_override = kit.gate
	# Two weak strips flank the one remaining service lamp. Limit its
	# shadow to the room and the immediate walk up to the entrance.
	var key := shell.get_node("WorkLight1_0") as OmniLight3D
	key.shadow_enabled = true
	key.shadow_bias = .047
	key.shadow_normal_bias = .54
	key.distance_fade_shadow = 23.
	key.distance_fade_begin = 27.
	key.distance_fade_length = 5.
	key.light_color = Color("eaf1df")
	key.light_energy = 5.25
	var head := shell.get_node("WorkLight0_0") as OmniLight3D
	head.light_color = Color("ffc378")
	head.light_energy = 2.7
	var entrance := shell.get_node("WorkLight2_0") as OmniLight3D
	entrance.light_color = Color("b9dbe0")
	entrance.light_energy = 2.2
	if gate:
		var body := gate.get_parent().get_parent()
		for old: Label3D in body.find_children("*","Label3D",false,false):
			old.hide()
	legend(shell,"VAULT 25",Vector3(0.,6.27,-1.569),3.85,Color("353c3b"))
	legend(shell,"MAIN INTAKE",Vector3(0.,3.76,-23.987),2.92,Color("804023"))
	shell.set_meta("eden_finishes",true)


# Painted on the existing lintel and rear wall. The intake legend gives
# the player at the far end a bearing even after the gate has gone.
static func legend(shell: Node3D, words: String, at: Vector3, width: float, ink: Color) -> void:
	var letters := Label3D.new()
	letters.text = words
	letters.font = preload("res://addons/phantom_camera/fonts/Nunito-Black.ttf")
	letters.font_size = 108
	var span := letters.font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,108).x
	letters.pixel_size = width/span
	letters.position = at
	letters.modulate = ink
	letters.outline_size = 0
	letters.shaded = true
	letters.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	letters.double_sided = false
	letters.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	letters.visibility_range_end = 63.
	letters.visibility_range_end_margin = 8.
	shell.add_child(letters)
