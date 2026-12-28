class_name Blast
extends Node3D

# Explosions on the road: a small pool of fireballs, and one rule for who gets hurt and thrown.
const POOL := 5
const LIFE := .55
const SOUNDS := {"blast":"res://archive/sfx/car.blast.ogg","wreck":"res://archive/sfx/car.wreck.ogg"}
var rigs := []
var next := 0
var game


static func pool(session) -> Blast:
	var node: Blast = session.get_node_or_null("Blast")
	if not node:
		node = Blast.new()
		node.game = session
		node.name = "Blast"
		session.add_child(node)
	return node


# Hurt every hostile in reach, less toward the edge, and throw them. The player's own truck is only rocked.
static func at(session, point: Vector3, radius: float, damage: int, big := false, spare = null) -> void:
	pool(session).show_at(point,radius,big)
	var car = session.car
	for body in session.targets.duplicate():
		if body==spare or not is_instance_valid(body) or body.collision_layer==0:
			continue
		var way: Vector3 = body.global_position-point
		var room := maxf(0,way.length()-(1.6 if body.has_meta("road") else .4))
		if room>=radius:
			continue
		var share := 1-.6*room/radius
		way.y = 0
		var push := (way.normalized()*7+Vector3.UP*5)*share
		if body.has_meta("road"):
			body.shove(push)
		else:
			car.ram.launch(body,push)
		session.hurt(body,maxi(1,roundi(damage*share)))
	var near: float = car.global_position.distance_to(point)
	if near<radius*2.2 and not car.freeze:
		var away: Vector3 = point.direction_to(car.global_position)
		car.apply_central_impulse((away*Vector3(1,0,1)+Vector3.UP*.4)*car.mass*1.6*(1-near/(radius*2.2)))
	if car.driving:
		car.view.jolt(clampf(1.3-near/40,0,.9))


func _init() -> void:
	top_level = true
	for i in POOL:
		var root := Node3D.new()
		add_child(root)
		var balls := []
		for row in [[2.4,Color("ff7a24"),3.0],[1.5,Color("ffd08a"),4.2],[3.4,Color("ff4a12"),1.5]]:
			var ball := ShotFx.sprite(row[0],row[1],row[2],true)
			root.add_child(ball)
			balls.append(ball)
		var light := OmniLight3D.new()
		light.light_color = Color("ff9a4a")
		light.omni_range = 16
		light.light_bake_mode = Light3D.BAKE_DISABLED
		root.add_child(light)
		var few: bool = Picture.simple()
		var smoke := VfxParts.puff(root,8 if few else 16,2.1,.8,4.2)
		smoke.one_shot = true
		smoke.explosiveness = .9
		smoke.color = Color(.13,.115,.1,.8)
		smoke.spread = 80
		smoke.initial_velocity_min = 1.5
		smoke.initial_velocity_max = 5.5
		var sparks := VfxParts.grit(root,12 if few else 26,Vector3(.035,.32,.035),true)
		sparks.lifetime = .7
		sparks.initial_velocity_min = 7
		sparks.initial_velocity_max = 19
		sparks.spread = 85
		var clods := VfxParts.grit(root,10 if few else 20,Vector3(.14,.1,.16),false)
		clods.lifetime = 1.1
		clods.initial_velocity_min = 5
		clods.initial_velocity_max = 13
		clods.spread = 60
		clods.color = Color("4a3a2b")
		for cloud in [smoke,sparks,clods]:
			cloud.direction = Vector3.UP
		var voice := AudioStreamPlayer3D.new()
		voice.unit_size = 16
		voice.max_distance = 260
		root.add_child(voice)
		root.hide()
		rigs.append({"root":root,"balls":balls,"light":light,"clouds":[smoke,sparks,clods],"voice":voice,"left":0.0,"size":1.0})


func show_at(point: Vector3, radius: float, big: bool) -> void:
	var rig: Dictionary = rigs[next]
	next = (next+1)%POOL
	rig.root.global_position = point+Vector3.UP*.6
	rig.root.show()
	rig.left = LIFE
	rig.size = radius/5.0*(1.35 if big else 1.0)
	for ball: Node3D in rig.balls:
		ball.position = Vector3(randf_range(-.5,.5),randf_range(0,.8),randf_range(-.5,.5))*rig.size
	for cloud: CPUParticles3D in rig.clouds:
		cloud.restart()
	play(rig.voice,"wreck" if big else "blast",point)


func play(voice: AudioStreamPlayer3D, id: String, point: Vector3) -> void:
	if ResourceLoader.exists(SOUNDS[id],"AudioStream"):
		voice.stream = load(SOUNDS[id])
		voice.pitch_scale = randf_range(.8,1.05)
		voice.volume_db = 4+Feel.live.sfx_gain
		voice.play()
	game.sounds.at("blast",point,2.0,.9)


func _process(delta: float) -> void:
	for rig in rigs:
		if rig.left<=0:
			continue
		rig.left -= delta
		var hot := clampf(rig.left/LIFE,0,1)
		for i in 3:
			rig.balls[i].visible = hot>0
			rig.balls[i].scale = Vector3.ONE*maxf(.01,rig.size*(.4+1.5*sqrt(1-hot))*smoothstep(0,.5,hot))
		rig.light.light_energy = 9*hot*hot
