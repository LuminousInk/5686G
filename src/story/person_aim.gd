extends RefCounted

# The ones with rifles pick a target they can see, take their time, and do not always hit.
static func stand(body: Person, delta: float) -> void:
	if body.post().get("clip","")!="aim" or not body.game.people.armed:
		return
	body.reload -= delta
	if body.flash and body.reload<float(body.get_meta("beat",1.6))-.07:
		body.flash.hide()
	if body.reload>0:
		return
	body.reload = randf_range(1.3,2.1)
	body.set_meta("beat",body.reload)
	var eye := body.global_position+Vector3.UP*1.5
	var best := 34.0
	var goal: Node3D
	for enemy in body.game.yard.defense.attackers:
		if not is_instance_valid(enemy) or not body.game.targets.has(enemy) or not enemy.visible:
			continue
		var chest := Creatures.middle(enemy)
		var away := eye.distance_to(chest)
		if away<minf(best,Weather.reach(34.0,enemy.position)) and body.game.ray(eye,chest,[body.get_rid(),body.game.player.get_rid()]).get("collider")==enemy:
			best = away
			goal = enemy
	if not goal:
		return
	body.figure.rotation.y = atan2(goal.global_position.x-eye.x,goal.global_position.z-eye.z)
	if not body.flash:
		body.flash = Person.Rig.barrel_flash()
		body.figure.add_child(body.flash)
	body.flash.show()
	body.game.audio.spatial("combat.enemy_shot",eye)
	if randf()<.65:
		body.game.people.hits += 1
		body.game.hurt(goal,7)
