extends RefCounted


# Loading can leave the game and raw touch handler alive behind the title.
static func retry_title(play) -> bool:
	var desk = play.beta.menu
	for i in 2500:
		if is_instance_valid(play.beta.game) and desk.loading:
			break
		await play.process_frame
	if not play.check(is_instance_valid(play.beta.game) and desk.loading,"stock load has a session"):
		return false
	play.tap(2,desk.get_global_transform_with_canvas()*desk.cancel_target().get_center())
	for i in 2500:
		if not desk.loading:
			break
		await play.process_frame
	await play.ticks()
	if not play.check(desk.opened and desk.campaign_entry(),"cancel loading back to title"):
		return false
	var start: Vector2 = desk.get_global_transform_with_canvas()*desk.front_page.box(0).get_center()
	play.touch(3,start,true)
	play.tap(4,start)
	play.touch(3,start,false,true)
	play.check(not desk.loading,"canceled and foreign taps leave title in place")
	play.touch(3,start,true)
	play.drag(3,start,Vector2.ZERO-start)
	play.touch(3,start,false)
	play.check(not desk.loading,"dragging off New story cancels the tap")
	play.tap(3,start)
	return play.check(desk.loading,"New story accepts a touch after canceled load")


# Use the stock truck's real door and the yard navigation route. The driver
# covers the distance using the left stick and turns with a right-side drag.
static func run(play) -> void:
	var game = play.game
	var car = game.car
	var player: FPSController = game.player
	var t: Thumbs = play.t
	var stick := Thumbs.Layout.stick_center(t.size)
	var radius := Thumbs.Layout.stick_radius(t.size)
	var look := t.size*Vector2(.66,.32)
	var door: Vector3 = car.space.step_out()
	if not play.check(door.is_finite(),"truck has a reachable door"):
		return
	var nav: RID = game.get_world_3d().navigation_map
	var route := NavigationServer3D.map_get_path(nav,player.position,door,true,2)
	play.touch(1,stick,true)
	for at in route:
		for step in 400:
			var way: Vector3 = at-player.position
			if Vector2(way.x,way.z).length()<.45:
				break
			var heading := player.rotation.y-atan2(-way.x,-way.z)
			play.drag(1,stick,Vector2.UP.rotated(heading)*radius)
			await play.physics_frame
	play.touch(1,stick,false)
	await play.ticks(12)
	var to_car: Vector3 = car.position+Vector3.UP-player.camera.global_position
	var yaw := angle_difference(atan2(-to_car.x,-to_car.z),player.rotation.y)
	var pitch := player.camera.rotation.x-atan2(to_car.y,Vector2(to_car.x,to_car.z).length())
	play.touch(7,look,true)
	play.drag(7,look,Vector2(yaw,pitch)*t.size.x/2.5)
	play.touch(7,look,false)
	await play.ticks()
	if not play.check(t.walk_focus.begins_with("Drive"),"walk and turn to the actual truck"):
		return
	play.tap(2,play.pad("E"))
	await play.ticks()
	if not play.check(t.mode=="drive" and car.driving,"DRIVE enters the truck"):
		return
	play.touch(1,stick,true)
	play.drag(1,stick,Vector2.LEFT*radius*.6)
	play.touch(2,play.pad("gas"),true)
	play.touch(7,look,true)
	play.drag(7,look,Vector2.RIGHT*20)
	await play.ticks(12)
	play.check(car.axis.x>.4 and car.axis.y==1 and car.view.gaze.x<-.1 and car.pace()>.1,"steer, accelerate and look together")
	play.touch(2,play.pad("gas"),false,true)
	await play.ticks()
	play.check(car.axis.y==0 and car.axis.x>.4 and t.gaze==7,"cancel GAS independently")
	play.touch(7,look,false)
	play.touch(1,stick,false)
	await play.ticks(30)
	play.check(car.axis.is_zero_approx() and t.gaze<0,"vehicle releases all axes")
	play.tap(8,play.pad("fire"),true)
	await play.ticks()
	play.check(car.guns.heat.roof_mount==0,"canceled mounted FIRE stays idle")
	play.tap(8,play.pad("fire"))
	# A recycled contact index must be free before the next input poll.
	play.touch(8,look,true)
	await play.ticks()
	play.check(car.guns.heat.roof_mount>0 and not t.fire,"quick mounted FIRE reaches one poll")
	play.check(t.gaze==8,"mounted tap immediately frees the finger index")
	play.touch(8,look,false)
	play.tap(9,play.pad("E"),true)
	await play.ticks()
	play.check(car.driving,"canceled EXIT stays in the truck")
	play.tap(9,play.pad("E"))
	await play.ticks()
	play.check(not car.driving and t.mode=="walk","EXIT returns control to the walking player")
