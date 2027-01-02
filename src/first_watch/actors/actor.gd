extends Node3D

# All garments and hair share the original Quaternius skeleton and bind pose.
# Only material overrides change. Packed meshes and animation clips are shared.
const PARTS = "res://first_watch/actors/"
const BODIES = ["male", "female"]
const HAIR = ["SimpleParted", "Buzzed", "Buns", "Long", ""]
const SKIN = ["fff5ef", "f3ded0", "ddb29b", "c19074", "97614e", "704639"]
const TINT = ["413837", "754839", "b96742", "edc47a", "a49c96", "efe6d1"]
const DYES = ["9e693c", "88342a", "59614a", "365965", "343c4c", "c7bca0"]
const CANVAS = preload("res://first_watch/actors/duck.gdshader")
const CLOTH = preload("res://first_watch/actors/canvas.gdshader")

var rig: Node3D
var skel: Skeleton3D
var anim: AnimationPlayer
var form := -1
var outfit := {}
var materials := {}
var action := ""
var reach
var stance
var shapes := {}
var blink_time := 1.64
var blink_count := 0
var inflection := .0
var warmth := .0
var talking := .0
var jaw := .0
var phoneme := .0
var age := .0
var facial_motion := true
# Optional generic Afterstorm caption expression on this existing face only.
var caption_beat := 0
var caption_progress := 1.
var caption_cue := Vector2.ZERO


func dress(look: Dictionary) -> void:
	var index := int(look.get("body", 0))
	if form != index:
		if is_instance_valid(rig):
			rig.free()
		form = index
		rig = load(PARTS + BODIES[index] + ".glb").instantiate()
		add_child(rig)
		skel = rig.get_node("Rig/Skeleton3D")
		anim = rig.get_node("AnimationPlayer")
		reach = preload("res://first_watch/actors/reach.gd").new()
		skel.add_child(reach)
		stance = null
		# Only the named physical camp survivors. The preview, medical scene
		# and handoff all use this same actor script.
		if get_parent() is StaticBody3D and get_parent().has_meta("camp"):
			stance = preload("res://first_watch/actors/watch_stance.gd").attach(self,get_parent().get_meta("camp"))
		shapes.clear()
		for mesh in skel.get_children():
			if not mesh is MeshInstance3D:
				continue
			# The poses move the head well outside its standing bounds.
			mesh.extra_cull_margin = .93
			for i in mesh.get_blend_shape_count():
				var key := String(mesh.mesh.get_blend_shape_name(i))
				if not key in shapes:
					shapes[key] = []
				shapes[key].append([mesh,i])
		anim.animation_finished.connect(_ended)
		action = ""
	outfit = look.duplicate()
	blink_time = .93+.37*int(look.get("skin",0))+.216*int(look.get("dye",0))
	inflection = float(look.get("brow",.36))
	warmth = float(look.get("warmth",.08))
	materials.clear()
	var hair := "Hair" + String(HAIR[look.get("hair", 0)])
	var jacket := bool(look.get("coat", false))
	for part in skel.get_children():
		if not part is MeshInstance3D:
			continue
		var key := String(part.name)
		part.visible = true
		if key.begins_with("Hair"):
			part.visible = key == hair or (key == "HairBeard" and bool(look.get("beard", 0)))
		if "Pauldron" in key or "Bracer" in key:
			part.visible = bool(look.get("plates", false))
		if key == "Scarf":
			part.visible = bool(look.get("scarf", true))
		if key == "Webbing":
			part.visible = jacket
		if part.visible:
			part.material_override = _material(key, look)
	if action.is_empty():
		pose("rest")


func _material(key: String, look: Dictionary) -> Material:
	if key == "Hands" and look.get("gloves",false):
		var glove := StandardMaterial3D.new()
		glove.albedo_color = Color("92a69e")
		glove.roughness = .58
		glove.normal_enabled = true
		glove.normal_texture = load(PARTS + BODIES[form] + "_n.webp")
		glove.normal_scale = .31
		return glove
	if key in ["Jacket","Scarf","Webbing"] or key.begins_with("Sleeve"):
		if not materials.has("duck"):
			var duck := ShaderMaterial.new()
			duck.shader = CANVAS
			duck.set_shader_parameter("dye", Color(DYES[look.get("dye",0)]))
			duck.set_shader_parameter("band", Color(DYES[look.get("band",1)]))
			materials.duck = duck
		return materials.duck
	var cloth := key.begins_with("Coat")
	var base: String = BODIES[form]
	var tint := Color(SKIN[look.get("skin", 0)])
	if cloth:
		base = "jeans" if key == "CoatLegs" else "boots" if key.begins_with("CoatFeet") else "coat"
	elif key.begins_with("Hair") or key == "Eyebrows":
		base = "hair2" if key in ["HairLong","HairBuns"] or key == "Eyebrows" and form == 1 else "hair1"
		tint = Color(TINT[look.get("tint", 0)])
	elif key == "Eyes":
		base = "eye"
		tint = Color.WHITE
	if materials.has(base):
		return materials[base]
	if cloth:
		var cloth_material := ShaderMaterial.new()
		cloth_material.shader = CLOTH
		cloth_material.set_shader_parameter("cloth", load(PARTS + "coat.webp"))
		cloth_material.set_shader_parameter("stitch", load(PARTS + "coat_n.webp"))
		var pigment := Color("414851") if base == "jeans" else Color(DYES[look.get("dye",0)])
		cloth_material.set_shader_parameter("pigment", Color("554137") if base == "boots" else pigment)
		materials[base] = cloth_material
		return cloth_material
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(PARTS + base + ".webp")
	mat.albedo_color = tint
	mat.roughness = .24 if base == "eye" else .83
	mat.metallic_specular = .19
	if base in BODIES:
		mat.normal_enabled = true
		mat.normal_scale = .52
		mat.normal_texture = load(PARTS + base + "_n.webp")
	elif base.begins_with("hair"):
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	materials[base] = mat
	return mat


func pose(id: String, blend := .2, offset := 0.0) -> void:
	var clip: String = stance.clip(anim,id) if stance else id
	if not anim.has_animation(clip):
		return
	if action == id:
		if offset > 0. and anim.current_animation == clip:
			anim.seek(offset, true)
		return
	var snap := action.is_empty()
	action = id
	anim.play(clip, 0.0 if snap else blend)
	if snap or offset > 0:
		anim.seek(offset, true)


func _ended(id: StringName) -> void:
	if id == "pass" or id == "take":
		pose("rest")
	else:
		anim.play(id, .12)


func point(joint: String) -> Transform3D:
	return skel.global_transform * skel.get_bone_global_pose(skel.find_bone(joint))


func mount(prop: Node3D, joint: String) -> BoneAttachment3D:
	var hook := BoneAttachment3D.new()
	skel.add_child(hook)
	hook.bone_name = joint
	hook.add_child(prop)
	return hook


func _morph(id: String, value: float) -> void:
	for row in shapes.get(id,[]):
		row[0].set_blend_shape_value(row[1],value)


# Generic original Acting.QUESTION/GRAVE/DRY timing, adapted only to
# this actor's existing Concern and Soft morphs. No historical dialogue,
# new facial bones, model swaps or new speech source.
func caption_line(words: String) -> void:
	var line := words.to_lower()
	caption_beat = 1 if line.contains("?") else 2 if line.contains("sorry") or line.contains("dead") or line.contains("killed") else 3 if not line.is_empty() else 0
	caption_progress = 0.


func caption_step(progress: float) -> void:
	caption_progress = clampf(progress,0.,1.)


func clear_caption() -> void:
	caption_beat = 0
	caption_progress = 1.


func caption_hold(t: float, a: float, b: float, edge: float) -> float:
	return smoothstep(a,a+edge,t)*(1.-smoothstep(b-edge,b,t))


func caption_expression(delta: float) -> Vector2:
	var next := Vector2.ZERO
	var t := caption_progress
	if t<1.:
		match caption_beat:
			1: next = Vector2(.23,.12)*caption_hold(t,.14,1.09,.26)
			2: next = Vector2(.82,-.53)*caption_hold(t,.04,1.12,.38)
			3: next = Vector2(.28,.39)*caption_hold(t,.46,1.09,.31)
	caption_cue = caption_cue.lerp(next,1.-exp(-delta*13.))
	return caption_cue


func _process(delta: float) -> void:
	if stance:
		stance.step(self,delta)
	if not facial_motion or not is_visible_in_tree() or not skel:
		return
	age += delta
	blink_time -= delta
	if blink_time<-.171:
		blink_count += 1
		blink_time = 2.34+1.42*(.5+.5*sin(blink_count*4.13+float(form)))+.19*inflection
	var blink := smoothstep(-.015,.062,-blink_time)*(1.-smoothstep(.085,.167,-blink_time))
	_morph("Close",blink)
	var concern := inflection+.046*sin(1.83*age)+.14*talking
	var soft := warmth
	if (caption_beat!=0 or not caption_cue.is_zero_approx()) and shapes.has("Concern") and shapes.has("Soft"):
		var cue := caption_expression(delta)
		# Keep the already-authored face's baseline and available morph headroom.
		concern += minf(.22,maxf(0.,1.-concern))*cue.x
		soft = clampf(warmth+cue.y*.20,0.,1.)
	_morph("Concern",clampf(concern,0.,1.))
	_morph("Soft",soft)
	jaw = lerpf(jaw,talking,1.-exp(-delta*33.))
	_morph("Jaw",jaw)
	_morph("Round",phoneme*jaw)
