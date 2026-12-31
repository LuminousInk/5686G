extends RefCounted


# Loading can leave the game and raw touch handler alive behind the title.
static func retry_title(play) -> bool:
	var desk = play.beta.menu
	# On first boot the stock menu uses Godot's emulated mouse. Inject
	# a screen contact through Input so that conversion actually happens.
	var start: Vector2 = desk.get_global_transform_with_canvas()*desk.front_page.box(0).get_center()
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.position = play.root.get_screen_transform()*start
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	await play.process_frame
	if not play.check(desk.loading,"touch starts New story at the stock title"):
		return false
	if not await cancel_loading(play):
		return false
	start = desk.get_global_transform_with_canvas()*desk.front_page.box(0).get_center()
	play.touch(3,start,true)
	play.tap(4,start)
	play.touch(3,start,false,true)
	play.check(not desk.loading,"canceled and foreign taps leave title in place")
	play.touch(3,start,true)
	play.drag(3,start,-start)
	play.touch(3,start,false)
	play.check(not desk.loading,"dragging off New story cancels the tap")
	play.tap(3,start)
	return play.check(desk.loading,"New story accepts a touch after canceled load")


static func free_travel(play) -> bool:
	var desk = play.beta.menu
	await play.panel(play.beta.startup.title,"travel")
	await play.ticks()
	if not play.check(desk.exploring and desk.opened,"touch opens the Travel desk"):
		return false
	var at: Vector2 = play.Desk.layout(desk.size).rows[0].get_center()
	play.tap(2,at,true)
	play.check(not desk.loading,"canceled destination ignored")
	play.touch(2,at,true)
	play.drag(2,at,Vector2.DOWN*60)
	play.touch(2,at,false)
	play.check(not desk.loading,"drag off destination ignored")
	play.tap(2,at)
	if not await cancel_loading(play):
		return false
	play.tap(2,at)
	return play.check(desk.loading and desk.selected==0,"retry Boneyard by touch")


static func cancel_loading(play) -> bool:
	var desk = play.beta.menu
	for i in 2500:
		if is_instance_valid(play.beta.game) and desk.loading:
			break
		await play.process_frame
	if not play.check(is_instance_valid(play.beta.game) and desk.loading,"loading has a session"):
		return false
	play.tap(2,desk.get_global_transform_with_canvas()*desk.cancel_target().get_center())
	for i in 2500:
		if not desk.loading:
			break
		await play.process_frame
	await play.ticks()
	return play.check(desk.opened and desk.campaign_entry(),"cancel returns to the initial menu")


# Read the route, then cover the distance with the left stick.
static func walk(play, goal: Vector3) -> void:
	var game = play.game
	var player: FPSController = game.player
	var t: Thumbs = play.t
	var stick := Thumbs.Layout.stick_center(t.size)
	var radius := Thumbs.Layout.stick_radius(t.size)
	var nav: RID = game.get_world_3d().navigation_map
	var route := NavigationServer3D.map_get_path(nav,player.position,goal,true,2)
	var last := stick
	play.touch(1,stick,true)
	for at in route:
		for step in 400:
			var way: Vector3 = at-player.position
			if Vector2(way.x,way.z).length()<.45:
				break
			var heading := player.rotation.y-atan2(-way.x,-way.z)
			var next := stick+Vector2.UP.rotated(heading)*radius
			play.drag(1,last,next-last)
			last = next
			await play.physics_frame
	play.touch(1,last,false)
	await play.ticks(12)


# Use short swipes that remain inside the real viewport even for a U-turn.
static func face(play, point: Vector3) -> void:
	var player: FPSController = play.game.player
	var size: Vector2 = play.t.size
	var look := size*Vector2(.56,.32)
	for swipe in 14:
		var way := point-player.camera.global_position
		var yaw := angle_difference(atan2(-way.x,-way.z),player.rotation.y)
		var pitch := player.camera.rotation.x-atan2(way.y,Vector2(way.x,way.z).length())
		var delta := Vector2(yaw,pitch)*size.x/2.5
		if delta.length()<.25:
			break
		delta = delta.limit_length(size.y*.28)
		play.touch(7,look,true)
		play.drag(7,look,delta)
		play.touch(7,look+delta,false)
		await play.physics_frame


static func run(play) -> void:
	var game = play.game
	var car = game.car
	var t: Thumbs = play.t
	var stick := Thumbs.Layout.stick_center(t.size)
	var radius := Thumbs.Layout.stick_radius(t.size)
	var look := t.size*Vector2(.66,.32)
	var door: Vector3 = car.space.step_out()
	if not play.check(door.is_finite(),"truck has a reachable door"):
		return
	await walk(play,door)
	await face(play,car.position+Vector3.UP)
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
	if play.check(not car.driving and t.mode=="walk","EXIT returns control to the walking player"):
		await defend_gate(play)


static func defend_gate(play) -> void:
	var game = play.game
	var before: int = game.rounds
	var load_pad: Vector2 = play.pad("R")
	play.tap(2,load_pad,true)
	await play.ticks()
	play.check(game.rounds==before and game.seat==0,"canceled LOAD preserves the partial magazine")
	play.tap(2,load_pad)
	var full: int = game.rounds
	if not play.check(full>before and game.seat>0,"LOAD refills the partial magazine"):
		return
	play.tap(2,play.pad("fire"))
	for i in 180:
		if game.seat<=4:
			break
		await play.physics_frame
	play.check(game.rounds==full and game.seat>0,"a fresh reload outlasts an early tap")
	play.tap(2,play.pad("fire"))
	await play.ticks(10)
	play.check(game.rounds==full-1,"early FIRE tap waits for the magazine to seat")
	var gate: Vector3 = game.story.locate("gate")
	var road: Vector3 = game.player.position-gate
	road.y = 0
	await walk(play,gate+road.normalized()*9)
	var wave = game.yard.defense
	for step in 120:
		if wave.active:
			break
		await play.physics_frame
	if not play.check(wave.active and game.director.label=="raid_prologue","stick approach triggers the opening defense"):
		return
	var hits := 0
	for step in 1500:
		await play.physics_frame
		if game.story.at("act1_timetable","meet") or game.hp<=0:
			break
		if game.delay or game.seat:
			continue
		if game.rounds==0:
			play.tap(2,play.pad("R"))
			continue
		for body in wave.attackers:
			if not is_instance_valid(body) or not game.targets.has(body):
				continue
			var eye: Vector3 = game.player.camera.global_position
			var point: Vector3 = body.get_child(0).global_position
			if game.ray(eye,point,[game.player.get_rid()]).get("collider")!=body:
				continue
			await face(play,point)
			if not is_instance_valid(body):
				break
			var hp: int = body.get_meta("hp")
			play.tap(2,play.pad("fire"))
			await play.ticks(2)
			if not is_instance_valid(body) or body.get_meta("hp",hp)<hp:
				hits += 1
			break
	play.check(hits>0,"camera swipes and FIRE hit live attackers")
	if play.check(game.hp>0 and game.story.at("act1_timetable","meet"),"touch controls clear the opening defense"):
		await quit_from_pause(play)


# End the real session through the stock pause control. Losing contact or
# dragging off the button must leave the unsaved session available.
static func quit_from_pause(play) -> void:
	await play.ticks(12)
	play.tap(1,play.pad("Escape"))
	await play.ticks(8)
	var screen: PadScreen = play.game.hud.screen
	var point := Vector2.INF
	for spot in screen.spots:
		if spot.get("key","")=="Q":
			point = screen.get_global_transform_with_canvas()*spot.rect.get_center()
	if not play.check(play.paused and screen.kind=="pause" and point.is_finite(),"live stock pause Quit control"):
		return
	play.touch(2,point,true)
	play.touch(2,point,false,true)
	if not play.check(play.paused and not play.beta.closing,"canceled Quit keeps the session open"):
		return
	play.touch(2,point,true)
	play.tap(3,point)
	play.check(not play.beta.closing,"second finger cannot confirm Quit")
	play.drag(2,point,-point)
	play.touch(2,point,false)
	play.check(not play.beta.closing,"drag-off cancels Quit even on return")
	play.touch(2,point,true)
	play.t.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	play.touch(2,point,false)
	play.check(not play.beta.closing,"focus loss cancels a pending Quit")
	play.touch(2,point,true)
	await play.ticks()
	play.check(not play.beta.closing,"holding Quit waits for release")
	play.touch(2,point,false)
	play.check(play.beta.closing,"deliberate Quit release starts shutdown")
