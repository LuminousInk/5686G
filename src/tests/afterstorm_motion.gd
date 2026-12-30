extends SceneTree

# Exercise the distributed cast in a clean main scene, including the real
# story pedestrian whose daily round crosses the south end of the charge lane.
const Trial = preload("res://tests/ai_checks.gd")
const Company = preload("res://afterstorm/cast/company.gd")
var game
var player: FPSController
var strikes: Array[Vector3] = []
var failed := 0
var lift := 0.
var angles: Array[float] = []
var samples := 0


func _initialize() -> void:
	run.call_deferred()


func expect(ok: bool, description: String) -> void:
	if not ok:
		failed += 1
	print("PASS " if ok else "FAIL ",description)


func wait(n: int) -> void:
	for i in n:
		await physics_frame


func step(_point: Vector3, force: float, side: int) -> void:
	strikes.append(Vector3(force,side,player.step_phase))


func place(point: Vector3) -> void:
	player.move(Vector2.ZERO)
	player.velocity = Vector3.ZERO
	player.position = point
	player.rotation = Vector3.ZERO
	player.camera.rotation = Vector3.ZERO
	await wait(12)
	strikes.clear()


func footwork() -> void:
	player.step_contact.connect(step)
	await place(Vector3(-3,.003,11))
	player.move(Vector2.UP,false,true)
	await wait(2)
	expect(player.velocity.z<0 and player.velocity.z>-2.,"Keys accelerate from rest")
	await wait(72)
	var clean := strikes.size()>=3
	var prior := 0.
	for event in strikes:
		clean = clean and event.x>.69 and event.x<1.26 and prior!=event.y
		clean = clean and ((event.y<0)==(event.z<PI))
		prior = event.y
	expect(clean,"Ground travel emits alternating heel contacts at the correct phase")
	await place(Vector3(-3,.003,11))
	player.move(Vector2.RIGHT,true,true)
	await wait(24)
	player.jump()
	await wait(14)
	strikes.clear()
	player.move(Vector2.LEFT,true,true)
	await wait(25)
	expect(player.velocity.x>4.7 and strikes.is_empty(),"Midair reversal preserves momentum and cannot plant a foot")
	player.move(Vector2.ZERO)
	await wait(40)
	expect(strikes.size()==1 and strikes[0].x>1.5,"Landing emits a single impact")
	await place(Vector3(17,.003,2.7))
	player.move(Vector2.DOWN,false,true)
	var previous := player.position.y
	var worst := 0.
	for i in 46:
		await physics_frame
		var level := player.position.y+player.stair_offset
		worst = maxf(worst,absf(level-previous))
		previous = level
	expect(player.position.y>.32 and worst<.075,"A 35 cm stair clears immediately while the eyes rise in smaller steps")
	var top := Trial.block(Vector3(0,28.5,10),Vector3(4,3,8))
	var lower := Trial.block(Vector3(0,28.31,2),Vector3(4,3,8))
	await place(Vector3(0,30.003,10))
	player.move(Vector2.UP,false,true)
	await wait(60)
	var release := player.position.z
	player.move(Vector2.ZERO,false,true)
	await wait(30)
	expect(release-player.position.z<.27 and player.is_on_floor() and absf(player.position.y-29.81)<.015,
		"Releasing walk at a shallow kerb brakes before the next stride")
	top.free()
	lower.free()
	player.step_contact.disconnect(step)


func sample(rig: Skeleton3D) -> void:
	samples += 1
	var left := rig.get_bone_global_pose(rig.find_bone("LeftFoot"))
	var right := rig.get_bone_global_pose(rig.find_bone("RightFoot"))
	lift = maxf(lift,absf(left.origin.y-right.origin.y))
	if samples<=72:
		return
	var eye := rig.global_transform*rig.get_bone_global_pose(rig.find_bone("LeftEye"))
	var toward := eye.origin.direction_to(game.conversation.camera.global_position)
	angles.append(eye.basis.y.angle_to(toward))


func utterance(actor: Node3D, face) -> void:
	var levels := PackedFloat32Array()
	for i in 64:
		levels.append(0. if i<15 else .84)
	var active := Company.voice(actor,"A line",levels)
	await wait(14)
	var rest: float = face.jaw.x
	await wait(14)
	expect(active and rest<.035 and face.jaw.x>.42 and face.emphasis>.28,
		String(actor.name)+" holds the jaw through silence and accents a recorded onset")
	Company.stop_voice(actor)
	await wait(16)
	expect(not face.voice and face.jaw.x<.025,String(actor.name)+" relaxes when a line stops early")


func talk(zone: Node3D) -> void:
	for label: String in ["Ticket","Dealer"]:
		var actor: Node3D = zone.get_node(label)
		var body: Node3D = actor.get_node("VisualRoot")
		await place(actor.global_position*Vector3(1,0,1)+Vector3(.28,.003,2.04))
		player.rotation.y = .132
		player.camera.rotation.x = -.286
		var rig: Skeleton3D
		var record: Callable
		if body.has_meta("footwork"):
			lift = 0.
			samples = 0
			angles.clear()
			body.rotation.y = .136+deg_to_rad(128. if label=="Ticket" else -115.)
			rig = body.get_meta("anatomy")
			record = sample.bind(rig)
			rig.skeleton_updated.connect(record)
		var opened: bool = game.interact()
		await wait(28)
		var ready: bool = game.conversation.active and game.conversation.speaker==actor
		if body.has_meta("expression"):
			var face = body.get_meta("expression")
			ready = ready and face.focused and face.syllables.size()>3
			ready = ready and body.get_meta("motion").current_animation.begins_with("talk")
		expect(opened and ready,label+" responds to the actual interaction")
		if rig:
			await wait(76)
			rig.skeleton_updated.disconnect(record)
			angles.sort()
			expect(lift>.032 and angles.size()>10 and angles[angles.size()/2]<deg_to_rad(3.),
				label+" turns with a lifted foot and looks at the listener")
			await utterance(actor,body.get_meta("expression"))
			if label=="Ticket":
				await preload("res://tests/afterstorm_phones.gd").new().run(self,actor)
		game.ticket.close()
		await wait(24)
		expect(not game.conversation.active and (not body.has_meta("expression") or
			not body.get_meta("expression").focused),label+" releases the portrait")
	# Simulate a restore unloading a sector before conversation teardown.
	var stand_in := Node3D.new()
	zone.add_child(stand_in)
	stand_in.position = player.position+Vector3.FORWARD*1.5
	var started: bool = game.conversation.start("ticket",stand_in)
	await wait(12)
	stand_in.free()
	game.ticket.close()
	await wait(30)
	expect(started and not game.conversation.active and game.conversation.speaker==null and
		player.camera.current,"An unloaded speaker returns control to the player and releases the portrait")


func roster() -> void:
	for person in game.people.here.values():
		var visible_later := false
		for part in person.find_children("*","MeshInstance3D",true,false):
			visible_later = visible_later or part.mesh is ArrayMesh
		expect(visible_later and person.life!=null,String(person.name)+" has a body and a performance")
	for id in game.enemies:
		var body := Trial.lone(id,Vector3(-14,.002,12))
		var brain = body.get_node("Brain")
		var posed := false
		for part in body.find_children("*","MeshInstance3D",true,false):
			posed = posed or part.mesh is ArrayMesh
		brain.enter("rush")
		brain.legs.gait(brain.spec.speed)
		if id=="tyrant" and brain.animator and brain.animator.has_meta("stride"):
			brain.legs.gait(12.075)
			expect(is_equal_approx(brain.animator.speed_scale*brain.spec.speed,12.075),
				"A raging Tyrant keeps pace with its fastest charge")
		await wait(3)
		expect(posed and brain.animator!=null and brain.animator.is_playing(),String(id)+" runs with visible mesh geometry")
		game.hurt(body,1)
		await wait(1)
		Trial.remove(body)


func sweep() -> void:
	Trial.hurry(5)
	await physics_frame
	game.people.armed = false
	var passer: Person = game.people.here["deacon"]
	passer.walking = false
	passer.wait = 40
	passer.global_position = Vector3(-.41,.003,23)
	await physics_frame
	# This offset used to stun a Tyrant on Deacon's shoulder as if he were
	# a masonry wall. Preserve both damage and the real wall test.
	await Trial.charge(expect)
	expect(absf(passer.position.x)>.7,"The bystander made room for the beast")
	await Trial.barrels(expect)
	await Trial.charge(expect)
	Trial.hurry(1)


func strike() -> void:
	await place(Vector3(0,.003,17.7))
	var body := Trial.lone("gandy",Vector3(0,.003,14))
	if not body.has_meta("hoist"):
		Trial.remove(body)
		return
	body.rotation.y = PI
	var brain = body.get_node("Brain")
	var rig: Skeleton3D = body.get_meta("hoist")
	brain.ploy.rest = 0
	brain.ploy.supply = 999
	var close := false
	for i in 65:
		brain.act()
		if brain.open_left==70:
			close = true
			for side: String in ["Left","Right"]:
				var bone := rig.find_bone(side+"MiddleIntermediate")
				var point := rig.to_global(rig.get_bone_global_pose(bone).origin)
				close = close and absf(point.y-body.global_position.y)<.14
			break
		await physics_frame
	expect(close,"Both armored fists reach ground level at the shock wave")
	Trial.remove(body)


func burst() -> void:
	await place(Vector3(0,.003,26))
	var body := Trial.lone("raider_veteran",Vector3(0,.003,14))
	if not body.has_meta("rifle_pose"):
		Trial.remove(body)
		return
	body.rotation.y = PI
	await wait(16)
	var brain = body.get_node("Brain")
	var worst := 0.
	var rounds := 0
	var last := 0.
	var drop := 0.
	for i in 62:
		var tip: Vector3 = brain.flash.global_position
		var axis: Vector3 = brain.flash.global_basis.z.normalized()
		var point := player.global_position+Vector3.UP
		var previous: int = brain.cooldown
		brain.act()
		if brain.cooldown>previous:
			worst = maxf(worst,axis.angle_to(tip.direction_to(point)))
			rounds += 1
		if rounds>0:
			drop = maxf(drop,last-tip.y)
		last = tip.y
		await physics_frame
	expect(rounds==3 and worst<deg_to_rad(2.) and drop<.08,
		"The veteran fires three aimed rounds without lowering the rifle between shots")
	Trial.remove(body)


func run() -> void:
	seed(41)
	var zone: Node3D = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	player = game.player
	Trial.tree = self
	Trial.game = game
	await wait(30)
	await footwork()
	await talk(zone)
	if game.targets.has(game.dummy):
		Trial.remove(game.dummy)
	await roster()
	await place(Vector3(0,.003,28))
	await sweep()
	await strike()
	await burst()
	await preload("res://tests/afterstorm_lunge.gd").new().run(self)
	Trial.game = null
	Trial.tree = null
	zone.free()
	await wait(3)
	print("Motion and cast failures ",failed)
	quit(failed)
