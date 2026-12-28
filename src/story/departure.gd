class_name Departure
extends Node

# No. 6 leaves the way it came in, with the tanker behind her: out of the stall, over the table, down the front road and gone.
signal gone
const PARTS := ["Locomotive6","BoilerValves"]
const FAR := 118.0
var game
var parts := []
var homes := []
var run := 0.0
var speed := 0.0
var puff := 0.0
var steam: GPUParticles3D
var tanker: Node3D


static func begin(session) -> Departure:
	var scene := Departure.new()
	scene.game = session
	session.add_child(scene)
	scene.start()
	return scene


func start() -> void:
	name = "Departure"
	for id in PARTS:
		var body: Node3D = game.get_parent().get_node_or_null(id)
		if body:
			parts.append(body)
			homes.append(body.transform)
			for part in body.find_children("*","CollisionShape3D",true,false):
				part.set_deferred("disabled",true)
	tanker = game.fixtures.release("fev_tanker")
	if tanker:
		parts.append(tanker)
		homes.append(tanker.transform)
		for part in tanker.find_children("*","CollisionShape3D",true,false):
			part.set_deferred("disabled",true)
	if game.score:
		game.score.bank.play("train.whistle")
		game.score.bank.duck(12,8)
	steam = cloud()
	parts[0].add_child(steam)
	steam.position = Vector3(5.6,4.7,0)


# Soft white from the stack, light enough for a phone.
func cloud() -> GPUParticles3D:
	var made := GPUParticles3D.new()
	made.amount = 72
	made.lifetime = 3.2
	made.local_coords = false
	made.visibility_aabb = AABB(Vector3(-30,-5,-30),Vector3(60,30,60))
	var way := ParticleProcessMaterial.new()
	way.direction = Vector3.UP
	way.spread = 16
	way.initial_velocity_min = 2.5
	way.initial_velocity_max = 5
	way.gravity = Vector3(.6,.5,0)
	way.angle_min = 0
	way.angle_max = 360
	way.scale_min = 1.1
	way.scale_max = 2.4
	var grow := Curve.new()
	grow.add_point(Vector2(0,.35))
	grow.add_point(Vector2(1,1))
	var size := CurveTexture.new()
	size.curve = grow
	way.scale_curve = size
	var fade := Gradient.new()
	fade.set_color(0,Color(.62,.63,.66,.34))
	fade.set_color(1,Color(.4,.42,.48,0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	way.color_ramp = ramp
	made.process_material = way
	var card := QuadMesh.new()
	card.size = Vector2.ONE*2.6
	var skin := StandardMaterial3D.new()
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.vertex_color_use_as_albedo = true
	skin.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	skin.albedo_texture = wisp()
	card.material = skin
	made.draw_pass_1 = card
	return made


# A ragged scrap of cloud: a soft disc eaten away by noise, so no two puffs show the same edge.
static func wisp() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 6
	noise.frequency = .022
	noise.fractal_octaves = 2
	var picture := Image.create(96,96,false,Image.FORMAT_RGBA8)
	for y in 96:
		for x in 96:
			var out := Vector2(x-47.5,y-47.5).length()/48
			var body := noise.get_noise_2d(x,y)*.7+.7
			picture.set_pixel(x,y,Color(1,1,1,clampf((1-out*out)*1.25*body-out*.28,0,1)))
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)


# Where she stands after so many metres: a straight run to the table, a slight turn on it, then straight south.
static func place(home: Transform3D, metres: float) -> Transform3D:
	var out := home.basis.x
	var table := Vector2(home.origin.x,home.origin.z).length()
	if metres<=table:
		return Transform3D(home.basis,home.origin+out*metres)
	var past := metres-table
	var turn := smoothstep(0,5,past)*wrapf(atan2(out.x,out.z),-PI,PI)
	return Transform3D(Basis(Vector3.UP,-turn)*home.basis,home.origin+out*table+Vector3.BACK*past)


func _physics_process(delta: float) -> void:
	speed = move_toward(speed,8.0,delta*.55)
	run += speed*delta
	for i in parts.size():
		parts[i].transform = place(homes[i],run)
	puff -= delta*(1+speed*.5)
	if puff<=0 and game.score:
		puff = 1.5
		game.score.bank.at("steam.hiss",parts[0].global_position+Vector3.UP*3,-4,.8)
	# Anyone on the rails is shouldered off them, not hurt.
	var man: CharacterBody3D = game.player
	var near: Vector3 = parts[0].global_transform.affine_inverse()*man.global_position
	if absf(near.x)<8.6 and absf(near.z)<2.4 and near.y<4:
		man.global_position += parts[0].global_basis.z*(signf(near.z) if near.z else 1.0)*delta*9
	if run>FAR:
		leave()


func leave() -> void:
	if game.score:
		game.score.bank.play("train.horn_far")
	for body in parts:
		body.hide()
	# Her place is kept in the stall in case an earlier save is loaded.
	for i in parts.size():
		parts[i].transform = homes[i]
	if tanker:
		tanker.queue_free()
	if steam:
		steam.emitting = false
	set_physics_process(false)
	gone.emit()
	queue_free()
