class_name StormLand
extends Node3D

# What it leaves: dust on everything that faces up, sand banked against the containers, and the tin where it fell.
# Two decals and one batch of drifts. None of it moves, thinks or collides.
const SPREAD := 128.0
const SAND := Color("b98a58")
var storm
var coats: Array[Decal] = []
var banks := MultiMeshInstance3D.new()
var litter := Node3D.new()


func _init(owner) -> void:
	storm = owner


func _ready() -> void:
	add_child(litter)
	# The yard floor and the stacks, then the shed's roof, which is a separate sheet so the floor under it stays swept.
	coat(false,Vector3(0,4,0),9.5)
	coat(true,Vector3(0,9.5,0),7)
	bank()


func keep(node: Node3D) -> void:
	node.reparent(litter)


func coat(roof: bool, at: Vector3, tall: float) -> void:
	var node := Decal.new()
	node.size = Vector3(SPREAD,tall,SPREAD)
	node.position = at
	node.texture_albedo = film(roof)
	node.normal_fade = .55
	node.upper_fade = .02
	node.lower_fade = .02
	node.modulate = SAND
	node.albedo_mix = 0
	node.hide()
	add_child(node)
	coats.append(node)


# Seen from above: streaked along the wind, thin where feet and wheels go, nothing where there is a roof.
static func film(roof: bool) -> ImageTexture:
	var side := 512
	var streak := FastNoiseLite.new()
	streak.seed = 31
	streak.frequency = .035
	streak.fractal_octaves = 4
	var image := Image.create(side,side,true,Image.FORMAT_RGBA8)
	var along := Weather.HEADING
	for y in side:
		for x in side:
			var p := Vector2(x-side*.5,y-side*.5)*SPREAD/side
			var u := p.dot(along)
			var v := p.cross(along)
			var a := .66+.62*streak.get_noise_2d(u*2.2,v*9)+.25*streak.get_noise_2d(p.x*14,p.y*14)
			var r := p.length()
			var angle := atan2(p.x,-p.y)
			var bay := r>18.6 and r<32.4 and angle>-.77 and angle<.95
			if bay!=roof:
				a *= 1.0-smoothstep(18.6,21,r) if bay else 0.0
			a *= smoothstep(SPREAD*.5,SPREAD*.42,maxf(absf(p.x),absf(p.y)))
			image.set_pixel(x,y,Color(1,1,1,clampf(a,0,1)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


# South faces take the most; the north end of each stack trails a tail.
func bank() -> void:
	var rows := []
	var dice := RandomNumberGenerator.new()
	dice.seed = 640
	for row in storm.game.cover_stacks:
		var hx := 1.17 if row[2] else 3.0
		var hz := 3.0 if row[2] else 1.17
		var at := Vector3(row[0],0,row[1])
		rows.append(Transform3D(Basis().scaled(Vector3(hx*2.5,dice.randf_range(.34,.78),dice.randf_range(1.1,2.0))),at+Vector3(dice.randf_range(-.3,.3),0,hz-.03)))
		rows.append(Transform3D(Basis(Vector3.UP,PI).scaled_local(Vector3(hx*2.2,dice.randf_range(.12,.3),dice.randf_range(.8,1.9))),at+Vector3(0,0,-hz+.03)))
		if dice.randf()<.7:
			rows.append(Transform3D(Basis(Vector3.UP,PI*.5).scaled_local(Vector3(hz*2.1,dice.randf_range(.12,.36),dice.randf_range(.5,1.1))),at+Vector3(hx-.03,0,.2)))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = StormKit.drift()
	many.instance_count = rows.size()
	for i in rows.size():
		many.set_instance_transform(i,rows[i])
	banks.multimesh = many
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Color("caa274")
	sand.albedo_texture = load("res://rendering/materials/soil_color.png")
	sand.normal_enabled = true
	sand.normal_texture = load("res://rendering/materials/soil_normal.png")
	sand.uv1_triplanar = true
	sand.uv1_world_triplanar = true
	sand.uv1_scale = Vector3.ONE*.3
	sand.roughness = 1
	banks.material_override = sand
	banks.layers |= Visuals.BOUNCED
	banks.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(banks)


func show_dust(level: float, growing: bool) -> void:
	for node in coats:
		node.visible = level>.01
		node.albedo_mix = clampf(level*.92,0,1)
	banks.visible = level>.05
	if growing:
		banks.scale.y = maxf(level,.01)
	if level<=.01:
		for child in litter.get_children():
			child.queue_free()
