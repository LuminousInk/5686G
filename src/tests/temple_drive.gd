extends SceneTree

# On a fresh save, stage the driver at Avenue B's west end. Use real
# steering and braking thereafter. Walk back by both notes and the garage.
const TURN := Vector2(140.,70.)
const RADIUS := 10.
var game
var car
var ticks := 0
var bumps := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	car = game.car
	for child in game.player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 12:
		await physics_frame
	game.player.position = car.position+Vector3.RIGHT*1.66
	if not car.enter_vehicle():
		printerr("Failed to enter truck")
		quit(1)
		return
	car.position = Vector3(101.,game.town.streets.height(101.,80.)+.588,80.)
	car.rotation = Vector3(0,PI*.5,0)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.settle()
	car.crashed.connect(contact)
	game.corridor.refresh(car.position)
	if not await drive() or not await explore():
		printerr("FAILED Temple drive and walk at ",game.player.position," truck ",car.position," health ",car.hp)
		quit(1)
		return
	print("PASS Temple | Avenue B to Main, both notes read, garage apron reached | walking ticks=",ticks," truck health=",car.hp," impacts=",bumps)
	quit()


func contact(severity: float, _way: Vector3, struck: Node) -> void:
	bumps += 1
	print("Truck impact ",struck.get_path() if struck else "", " severity ",severity," position ",car.position)


# Measured progress on the two straights and the quarter circle joining them.
func target(p: Vector2, look: float) -> Vector2:
	var off := p-TURN
	if off.x<0.:
		look += off.x
	elif off.y>0.:
		look += atan2(off.x,off.y)*RADIUS
	else:
		look += PI*.5*RADIUS-off.y
	if look<0.:
		return TURN+Vector2(look,RADIUS)
	if look>PI*.5*RADIUS:
		return TURN+Vector2(RADIUS,PI*.5*RADIUS-look)
	return TURN+Vector2(sin(look/RADIUS),cos(look/RADIUS))*RADIUS


func drive() -> bool:
	var hp: int = car.hp
	var start := true
	var error := 0.
	for i in 1650:
		var p := Vector2(car.position.x,car.position.z)
		var off := target(p,4.5)-p
		var left := Vector2(car.global_basis.x.x,car.global_basis.x.z)
		var steer := atan(3.35*2.*off.dot(left)/off.length_squared())/.6
		var speed: float = car.pace()
		var pedal := clampf((4.8-speed)*.5,-.6,.68)
		car.drive(Vector2(signf(steer)*pow(absf(steer),1./1.35),pedal))
		error = maxf(error,target(p,0.).distance_to(p))
		if start and p.x>=128.:
			start = false
			print("Avenue B at ",p," hull=",car.hp)
		if bumps or car.hp!=hp or error>1.2:
			printerr("Clearance lost ",p," lane error ",error)
			return false
		if p.y<47.35:
			break
		await physics_frame
	car.drive(Vector2(0.,-1.))
	for i in 240:
		await physics_frame
		if car.pace()<.97:
			car.drive(Vector2.ZERO,true)
		if car.linear_velocity.length()<.28:
			break
	print("Main Street stop ",car.position," hull=",car.hp," max lane error=",error)
	if start or bumps or car.hp!=hp or absf(car.position.z-45.)>1.2 or absf(car.position.x-150.)>.62:
		return false
	return car.exit_vehicle()


func explore() -> bool:
	var player = game.player
	player.rotation = Vector3.ZERO
	player.camera.rotation = Vector3.ZERO
	var exit_x: float = player.position.x
	if not await path([Vector2(exit_x,51.8),Vector2(149.8,54.),Vector2(149.8,64.4),Vector2(155.6,64.4)]):
		return false
	if not read_note("note_hotel"):
		return false
	if not await path([Vector2(149.4,64.),Vector2(145.7,63.5),Vector2(144.3,62.6)]):
		return false
	if not read_note("note_diner"):
		return false
	return await path([Vector2(145.6,63.45),Vector2(149.5,64.3),Vector2(149.5,71.5),
		Vector2(144.,77.),Vector2(139.,80.),Vector2(122.,80.),Vector2(107.,79.),Vector2(107.,74.5)])


func read_note(id: String) -> bool:
	var note: Node3D = game.fixtures.here.get(id)
	if not note:
		printerr("Missing ",id)
		return false
	var eye = game.player.camera
	eye.look_at(note.global_position)
	eye.force_update_transform()
	var verb: String = game.focus()
	if game.aim(3.5)!=note or verb!="Read" or not game.interact() or not game.story.read.has(id):
		printerr("Missed ",id," got ",verb," on ",game.aim(3.5))
		return false
	print(id," ",verb," ",game.modal.get_slice("\n",0))
	game.ticket.close()
	eye.rotation = Vector3.ZERO
	return true


func path(goals: Array) -> bool:
	for goal: Vector2 in goals:
		if not await walk(goal):
			return false
	return true


func walk(goal: Vector2) -> bool:
	var player = game.player
	for i in 410:
		var offset := goal-Vector2(player.position.x,player.position.z)
		if offset.length()<.095:
			player.move(Vector2.ZERO)
			for settle in 16:
				if player.is_on_floor():
					break
				await physics_frame
			print("Walk ",player.position," tick ",ticks)
			return player.is_on_floor()
		player.move(offset.normalized())
		ticks += 1
		await physics_frame
	printerr("Stuck en route to ",goal)
	for i in player.get_slide_collision_count():
		print("Against ",player.get_slide_collision(i).get_collider())
	return false
