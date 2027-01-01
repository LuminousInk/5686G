extends "res://tests/vehicle_first_watch.gd"

# Same New game and paid repair setup as vehicle_first_watch.gd.
# Collision fixtures are added only after boarding, then removed.
var jumps := 0


func obstacle(local: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	game.add_child(body)
	body.global_transform = car.global_transform*Transform3D(Basis.IDENTITY,local)
	return body


func enter() -> bool:
	face(car.global_position+Vector3.UP*1.3)
	await tap(KEY_E)
	await ticks(6)
	return check(car.driving,"board through the live prompt")


func drive() -> void:
	var driver: FPSController = game.player
	var spot: Vector3 = car.space.step_out()
	if not check(spot.is_finite(),"clear initial door"):
		return
	driver.global_position = spot
	driver.velocity = Vector3.ZERO
	await ticks(8)
	driver.jumped.connect(func(): jumps += 1)
	face(car.global_position+Vector3.UP*1.3)
	# Last movement and jump arrive just before boarding on the same input frame.
	key(KEY_W,true)
	await ticks(2)
	key(KEY_SPACE,true)
	key(KEY_E,true)
	key(KEY_E,false)
	key(KEY_W,false)
	key(KEY_SPACE,false)
	await ticks(15)
	if not check(car.driving and jumps==0,"queued jump did not fire during boarding"):
		return
	check(driver.direction.is_zero_approx() and driver.velocity.is_zero_approx(),"on-foot motion cleared on entry")
	await tap(KEY_E)
	await ticks(8)
	check(not car.driving and jumps==0 and driver.is_on_floor(),"no buffered jump fires when getting out")
	await ticks(70)
	await tap(KEY_C)
	await ticks(5)
	if not check(driver.crouched and await enter(),"board crouched"):
		return
	# This obstacle misses the door centre ray but overlaps the capsule at
	# ankle height. A crouched capsule queried at standing height misses it.
	var curb := obstacle(Vector3(1.82,.11,.3),Vector3(.14,.22,.4))
	await ticks(3)
	var side: Vector3 = car.to_local(car.space.step_out())
	check(side.x<0,"low obstruction diverts to the other door (%s)" % side)
	await tap(KEY_E)
	await ticks(6)
	check(not car.driving and driver.crouched and car.to_local(driver.global_position).x<0,"crouched driver exits on the clear side")
	curb.queue_free()
	await ticks(4)
	if not await enter():
		return
	# A lip just over a crouched head leaves no room to stand or reload.
	var lip := obstacle(Vector3(1.80,1.69,.3),Vector3(.16,.12,.4))
	await ticks(3)
	side = car.to_local(car.space.step_out())
	check(side.x<0,"leave full standing clearance under an overhang (%s)" % side)
	await tap(KEY_E)
	await ticks(5)
	check(not car.driving and driver.crouched and car.to_local(driver.global_position).x<0,"exit preserves crouch on the clear side")
	var saved_feet := driver.global_position
	await tap(KEY_F5)
	await tap(KEY_C)
	await ticks(6)
	check(not driver.crouched and driver.is_on_floor(),"can stand immediately after exiting")
	key(KEY_S,true)
	await ticks(7)
	key(KEY_S,false)
	await ticks(8)
	check(driver.global_position.distance_to(saved_feet)>.25,"walk away from the saved door")
	await tap(KEY_F9)
	await ticks(15)
	check(driver.global_position.distance_to(saved_feet)<.05 and not driver.crouched and driver.is_on_floor(),
		"standing reload fits the crouched exit position without displacement")
	lip.queue_free()
	await ticks(4)
	if not await enter():
		return
	# A low safety rail sits between the chassis and the first door. The
	# centre ray at seat height passes over it and the landing itself is clear.
	var rail := obstacle(Vector3(1.17,.55,.3),Vector3(.08,1.10,.9))
	await ticks(3)
	side = car.to_local(car.space.step_out())
	check(side.x<0,"do not pass through a rail to reach a clear landing")
	rail.queue_free()
	await ticks(4)
	var post := obstacle(Vector3(1.6,.52,.3),Vector3(.35,1.04,.4))
	await ticks(3)
	side = car.to_local(car.space.step_out())
	check(side.x<0,"do not spawn on top of a waist-high post")
	post.queue_free()
	await ticks(4)
	var curbstone := obstacle(Vector3(1.6,.08,.3),Vector3(.7,.16,.7))
	await ticks(3)
	side = car.to_local(car.space.step_out())
	check(side.x>0 and absf(side.y-.19)<.02,"a walkable kerb remains a valid exit")
	curbstone.queue_free()
	await ticks(4)
	var enclosure := []
	for sign_x in [-1.,1.]:
		enclosure.append(obstacle(Vector3(1.22*sign_x,1.5,0),Vector3(.08,3.,7.)))
		enclosure.append(obstacle(Vector3(0,1.5,3.04*sign_x),Vector3(3.,3.,.08)))
	var ceiling := obstacle(Vector3(0,2.6,0),Vector3(1.8,.12,2.))
	await ticks(4)
	await tap(KEY_E)
	check(car.driving and not driver.visible and driver.collision_layer==0,"no dismount through a sealed enclosure")
	ceiling.queue_free()
	await ticks(4)
	await tap(KEY_E)
	check(not car.driving and driver.visible and driver.global_position.y>2,"stock roof fallback remains available when clear")
	for wall in enclosure:
		wall.queue_free()
	await ticks(6)
	check(not driver in car.get_collision_exceptions(),"driver collision returns after the exit grace period")
