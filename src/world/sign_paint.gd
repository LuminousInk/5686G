extends RefCounted

# Names painted on the thing itself, on both faces, instead of words hanging in the air.
# A board that hangs above the ground also gets the two posts it must once have had.
static func on(part: Node3D, entry: Dictionary) -> void:
	var size: Array = entry.fallback_greybox.size
	var npc: bool = entry.asset_tag.begins_with("npc.")
	if npc:
		var name_tag := words(entry.fallback_greybox.label,.01)
		name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		name_tag.position.y = size[1]+.5
		name_tag.visibility_range_end = 6
		part.add_child(name_tag)
		return
	var board: bool = size[2]<.4
	var tall: float = size[1]*(.44 if board else .15)
	for side in [-1,1]:
		var text := words(entry.fallback_greybox.label,1.0)
		# Letters fill the board but never run off its ends.
		var span: float = maxf(1.0,text.text.length()*.52)
		text.pixel_size = minf(tall,size[0]*.86/span)/text.font_size
		text.position = Vector3(0,size[1]*(.5 if board else .72),side*(size[2]*.5+.012))
		text.rotation.y = 0.0 if side>0 else PI
		text.visibility_range_end = 40
		part.add_child(text)
	var lift: float = entry.get("local_position",[0,0,0])[1] if entry.has("local_position") else entry.transform.pos[1]
	if board and lift>1.0:
		var skin := StandardMaterial3D.new()
		skin.albedo_color = Color("5b4a3a")
		skin.roughness = .95
		for side in [-1,1]:
			var post := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(.11,lift+size[1]+.12,.11)
			post.mesh = box
			post.material_override = skin
			post.position = Vector3(side*(size[0]*.5-.14),(size[1]+.12-lift)*.5,-size[2]*.5-.056)
			post.layers |= Visuals.BOUNCED
			part.add_child(post)


static func words(line: String, pixel: float) -> Label3D:
	var text := Label3D.new()
	text.text = line
	text.font = HudArt.font()
	text.font_size = 64
	text.outline_size = 0
	text.pixel_size = pixel
	text.shaded = true
	text.double_sided = false
	text.modulate = Color("d8ccb2")
	return text
