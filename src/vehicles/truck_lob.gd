class_name TruckLob
extends RefCounted

# A barrel bomb thrown from the bed to where the driver looks. No ammo, only a wait.
const EVERY := 2.4
const RADIUS := 6.5
const DAMAGE := 130
const FALL := 16.0
const FAR := 62.0
var car
var game
var wait := 0.0
var bombs := []


func _init(vehicle) -> void:
	car = vehicle
	game = car.game


func ready() -> bool:
	return wait<=0


func throw() -> bool:
	if not car.driving or car.hp<=0 or wait>0:
		return false
	wait = EVERY
	var from: Vector3 = car.global_transform*Vector3(0,2.0,-1.5)
	var goal: Vector3 = car.guns.goal
	if not goal.is_finite():
		goal = car.global_transform*Vector3(0,0,30)
	var mark = car.guns.mark
	var lead: Vector3 = mark.vel if is_instance_valid(mark) and mark.has_meta("road") else Vector3.ZERO
	var way: Vector3 = (goal-from).limit_length(FAR)
	var time := clampf(Vector2(way.x,way.z).length()/34,.45,1.7)
	way += lead*time
	var body := Node3D.new()
	game.add_child(body)
	body.global_position = from
	var drum := Visuals.mount(body,{"mesh_path":"res://archive/yard/barrel.gltf"})
	if drum:
		drum.scale = Vector3.ONE*.62
		drum.position.y = -.28
	else:
		game.yard.block(body,Vector3(.36,.52,.36),Vector3.ZERO,Color("8b3a22"))
	var fuse := ShotFx.sprite(.55,Color("ff7a24"),3.2)
	fuse.position.y = .35
	body.add_child(fuse)
	bombs.append({"node":body,"vel":way/time+Vector3.UP*FALL*time*.5,"left":3.5,"spin":Vector3(randf_range(5,9),0,randf_range(-4,4))})
	car.view.jolt(.25)
	car.sound.thump(.8)
	return true


func tick(delta: float) -> void:
	wait = maxf(0,wait-delta)
	for bomb in bombs.duplicate():
		bomb.left -= delta
		var node: Node3D = bomb.node
		var from := node.global_position
		bomb.vel.y -= FALL*delta
		var to: Vector3 = from+bomb.vel*delta
		var hit: Dictionary = game.ray(from,to,[car.get_rid(),game.player.get_rid()])
		var boom: bool = not hit.is_empty() or bomb.left<=0
		# Close enough counts. A bomb that skims a roof should not sail on.
		for body in game.targets:
			if is_instance_valid(body) and body.collision_layer and to.distance_to(body.global_position+Vector3.UP)<2.1:
				boom = true
		node.global_position = hit.get("position",to)
		node.rotation += bomb.spin*delta
		if boom:
			bombs.erase(bomb)
			var at := node.global_position
			node.queue_free()
			var down := 0
			for body in game.targets:
				if is_instance_valid(body) and at.distance_to(body.global_position)<RADIUS:
					down += 1
			Blast.at(game,at,RADIUS,DAMAGE+int(game.progress.bonus("vehicle_damage"))*3)
			if down:
				game.hit = 9
				game.audio.cue("combat.hit_confirm")


func clear() -> void:
	for bomb in bombs:
		bomb.node.queue_free()
	bombs.clear()
	wait = 0
