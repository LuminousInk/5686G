extends RefCounted

# A grounded standing point within the existing bay's real proximity gate.
static func bay_stand(game,car)->Vector3:
	var terminal:Vector3=car.bay.terminal.global_position
	var toward:Vector3=(car.global_position-terminal)*Vector3(1,0,1)
	if toward.length()<.01: toward=Vector3.FORWARD
	toward=toward.normalized()
	for radius in [1.25,1.75,2.25]:
		for angle in [0.,PI/4,-PI/4,PI/2,-PI/2,3*PI/4,-3*PI/4,PI]:
			var at:Vector3=terminal+toward.rotated(Vector3.UP,angle)*radius
			var ground:Dictionary=game.ray(at+Vector3.UP*1.5,at-Vector3.UP*3,[game.player.get_rid()])
			if ground.is_empty() or ground.normal.y<.8 or not car.space.room(ground.position): continue
			at=ground.position+Vector3.UP*.03
			if at.distance_to(terminal)<4 and at.distance_to(car.global_position)<4.6:
				return at
	return Vector3.INF



static func place_for_bay(game,car)->bool:
	var stand:=bay_stand(game,car)
	if not stand.is_finite(): return false
	game.player.position=stand
	return car.bay.near()


static func place_for_boarding(game,car)->bool:
	var stand:Vector3=car.space.step_out()
	if not stand.is_finite(): return false
	game.player.position=stand
	return true
