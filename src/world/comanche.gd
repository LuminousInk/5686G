extends RefCounted

# Batches are local to one replaceable resolver slot.
const RED := "ed3926"
const BONE := "f1dcaf"
const COAL := "292925"
const AQUA := "459594"
const RUST := "af582e"
const LIGHT := "ffbc58"
static var paints := {}
var groups := {}
var visual: Node3D


func dress(part: StaticBody3D, tag: String) -> void:
	visual = part.get_node("VisualRoot")
	match tag:
		"landmark.red_rocket": station(part)
		"vehicle.comanche_buggy": interceptor()
		"landmark.chop_shop": garage()
	publish(tag)


# The reviewed original shell occupies the same existing station slot. Keep the
# separately authored faction awning, its support collision and its branding.
func dress_station_extension(part: StaticBody3D) -> void:
	visual = part.get_node("VisualRoot")
	station_extension(part)
	publish("landmark.red_rocket")


func publish(tag: String) -> void:
	for key in groups:
		groups[key].publish(visual,"Steel",paint(key.get_slice("/",0)))
		var node := visual.get_child(-1) as MultiMeshInstance3D
		node.visibility_range_end = 320 if tag.begins_with("landmark.") else 140


func paint(tone: String) -> StandardMaterial3D:
	if paints.has(tone):
		return paints[tone]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tone)
	mat.metallic = .35
	mat.roughness = .78
	if tone==LIGHT:
		mat.emission_enabled = true
		mat.emission = Color(tone)
		mat.emission_energy_multiplier = 2.1
	else:
		mat.albedo_texture = preload("res://rendering/materials/iron_color.png")
		mat.albedo_color *= 2.1
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE*.41
		mat.normal_enabled = true
		mat.normal_texture = preload("res://rendering/materials/iron_normal.png")
	paints[tone] = mat
	return mat


func piece(tone: String, pos: Vector3, size: Vector3, roll := 0., cylinder := false) -> void:
	var key := tone+("/tube" if cylinder else "/beam")
	if not groups.has(key):
		var batch := preload("res://world/static_batch.gd").new()
		if cylinder:
			var pipe := CylinderMesh.new()
			pipe.height = 1
			pipe.radial_segments = 12
			pipe.rings = 0
			batch.template = pipe
		else:
			batch.template = BoxMesh.new()
		groups[key] = batch
	var basis := Basis(Vector3.BACK,deg_to_rad(roll))*Basis.from_scale(size)
	groups[key].add(Transform3D(basis,pos))


func letters(words: String, pos: Vector3, height: float, tone: String) -> void:
	var label := Label3D.new()
	label.text = words
	label.font_size = 96
	label.pixel_size = height/96
	label.outline_size = 7
	label.modulate = Color(tone)
	label.position = pos
	label.visibility_range_end = 160
	visual.add_child(label)


func station(part: StaticBody3D) -> void:
	piece(BONE,Vector3(0,2.4,0),Vector3(17,7,10))
	piece(AQUA,Vector3(0,1,5.05),Vector3(17,1.5,.15))
	piece(RED,Vector3(0,5.9,0),Vector3(17.6,.5,10.6))
	piece(COAL,Vector3(0,6.7,4.8),Vector3(15,1.56,.32))
	letters("R E D   R O C K E T",Vector3(0,6.7,5.04),1.34,"ff5939")
	for x in [-5,0,5]:
		piece(COAL,Vector3(x,2.35,5.16),Vector3(4.38,4.5,.14))
		for i in 10:
			piece(AQUA if i in [6,7] else RUST,Vector3(x,.44+i*.42,5.26),Vector3(4.15,.36,.08))
		piece(LIGHT,Vector3(x,4.75,5.24),Vector3(2.12,.11,.16))
	station_extension(part)


func station_extension(part: StaticBody3D) -> void:
	piece(RED,Vector3(-2,5.65,10),Vector3(23,.61,12),-5)
	piece(BONE,Vector3(-2,5.64,16.04),Vector3(23,.16,.07),-5)
	for x in [-10,-5,0,5]:
		piece(LIGHT,Vector3(x,5.18-(x+2)*.087,10),Vector3(.16,.1,8))
	for x in [-10,6]:
		for side in [-1,1]:
			piece(COAL,Vector3(x+side*.76,2.65,12),Vector3(.36,6.35,.44),side*16)
		var post := CollisionShape3D.new()
		post.shape = BoxShape3D.new()
		post.shape.size = Vector3(2.4,5,.48)
		post.position = Vector3(x,2.8,12)
		part.add_child(post)
	var foot := Vector3(-10,6.5,12)
	var axis := Vector3.UP.rotated(Vector3.BACK,.35)
	piece(RED,foot+axis*3,Vector3(1.45,6.5,1.45),20,true)
	for y in [.6,4.5,5.9]:
		piece(BONE,foot+axis*y,Vector3(1.52,.22,1.52),20,true)
	for i in 5:
		var width := 1.42-i*.27
		piece(RED,foot+axis*(6.33+i*.41),Vector3(width,.43,width),20,true)
	piece(LIGHT,foot+axis*8.3,Vector3(.19,.26,.19))
	for side in [-1,1]:
		piece(RUST,foot+Vector3(side,1,0),Vector3(.4,2.6,.5),20+side*32)
	letters("ASPHALT COMANCHES",Vector3(-1.5,5.74,16.12),.62,BONE)


func garage() -> void:
	piece(RUST,Vector3(0,3.7,0),Vector3(16,10.6,23))
	piece(COAL,Vector3(0,9,0),Vector3(16.8,.41,23.8))
	for x in [-3.8,3.8]:
		piece(COAL,Vector3(x,3,11.55),Vector3(6.5,6.4,.18))
		for i in 8:
			piece(AQUA,Vector3(x,.5+.73*i,11.72),Vector3(6.2,.68,.13))
		piece(BONE,Vector3(x,7.25,11.56),Vector3(6.2,1.28,.2))
		for i in 6:
			piece(COAL,Vector3(x-2.5+i,7.25,11.7),Vector3(.85,1,.1))


func interceptor() -> void:
	piece(COAL,Vector3(0,.56,0),Vector3(1.76,.34,4.4))
	piece(RUST,Vector3(0,.91,0),Vector3(1.96,.51,4.05))
	piece(COAL,Vector3(0,1.45,-.4),Vector3(1.72,.78,1.86))
	piece(RUST,Vector3(0,1.85,-.4),Vector3(1.84,.12,2))
	for x in [-1,1]:
		for z in [-1.38,1.38]:
			piece(COAL,Vector3(x,.47,z),Vector3(1,.45,1),90,true)
			piece(RUST,Vector3(x*1.24,.47,z),Vector3(.5,.05,.5),90,true)
		piece(COAL,Vector3(x*.75,1.57,-1.62),Vector3(.18,1.87,.18),x*-8,true)
		piece(LIGHT,Vector3(x*.76,1.01,2.08),Vector3(.31,.22,.1))
		piece(RUST,Vector3(x*.86,1.47,.48),Vector3(.11,.92,.14))
	for i in 9:
		piece(COAL,Vector3((i-4)*.15,.84,2.1),Vector3(.1,.59,.3))
		piece(LIGHT,Vector3((i-4)*.16,1.98,.48),Vector3(.125,.11,.14))
