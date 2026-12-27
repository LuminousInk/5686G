extends LimboHSM

const Rig = preload("res://actors/humanoid.gd")
var actor: CharacterBody3D
var game
var spec: Dictionary
var states := {}
var stagger := 0
var clock := 0
var cooldown := 0
var patrol_origin: Vector3
var cover := Vector3.INF


func setup(body: CharacterBody3D, session, profile: Dictionary) -> void:
	actor = body
	game = session
	spec = profile
	patrol_origin = body.position
	for id in ["patrol","rush","attack","cover","stagger","dead"]:
		var state := LimboState.new()
		state.name = id
		state.call_on_enter(enter_state.bind(id))
		states[id] = state
		add_child(state)
	initial_state = states.patrol
	initialize(actor)
	set_active(true)


func motion_for(id: String) -> String:
	match id:
		"rush","cover": return "run"
		"patrol": return "walk" if spec.archetype=="bot" else "idle"
		"attack": return "aim"
		"stagger": return "hit"
	return "idle"

func enter_state(id: String) -> void:
	actor.set_meta("state",id)
	if id=="dead":
		actor.collision_layer = 0
		Rig.stop(actor)
		if actor.has_meta("rag"):
			actor.get_meta("rag").knock(&"UpperChest",actor.basis.z*20,"die")
		elif not Rig.animate(actor,"death",true,1.25):
			actor.create_tween().tween_property(actor.get_node("VisualRoot"),"rotation:x",1.53,.35)
		if actor.has_meta("lane"):
			var loot := {}
			for key in spec.drop:
				loot[key] = int(spec.drop[key])
			if game.bag.exchange(loot):
				actor.set_meta("drop",loot)
		actor.create_tween().tween_callback(actor.queue_free).set_delay(1.3)
		return
	if id=="stagger":
		Rig.animate(actor,"hit",true)
	else:
		Rig.animate(actor,motion_for(id))


func enter(id: String) -> void:
	if get_active_state()!=states[id]:
		change_active_state(states[id])


func hurt(remaining: int) -> void:
	if remaining<=0:
		enter("dead")
	elif spec.archetype in ["ghoul","deathclaw"]:
		stagger = 11
		enter("stagger")
		if actor.has_meta("rag"):
			actor.get_meta("rag").stagger(&"UpperChest",actor.basis.z*7)
	else:
		Rig.animate(actor,"hit",true)


func seek_cover() -> Vector3:
	var closest := 9.0
	var point := Vector3.INF
	for row in game.cover_stacks:
		var center := Vector3(row[0],0,row[1])
		var dist := actor.position.distance_to(center)
		if dist>=closest:
			continue
		var away: Vector3 = game.player.position.direction_to(center)
		var candidate := center+away*3.9
		var path: PackedVector3Array = game.yard.defense.route_between(actor.position,candidate)
		if path.size()>1 and path[-1].distance_to(candidate)<1:
			closest = dist
			point = path[1]
	return point


# Return true while this state owns motion. Otherwise the assault lane drives it.
func act() -> bool:
	clock += 1
	cooldown = maxi(0,cooldown-1)
	Rig.resume(actor,motion_for(actor.get_meta("state","patrol")))
	if stagger>0:
		stagger -= 1
		return true
	var target: Vector3 = game.player.position
	var distance := actor.position.distance_to(target)
	var clear: bool = distance<=spec.sight and game.ray(actor.position+Vector3.UP,target+Vector3.UP,[actor.get_rid()]).get("collider")==game.player
	if clear and distance<2.45:
		attack(60)
		return true
	if spec.archetype=="bot" and not clear and clock<105:
		enter("patrol")
		var lane: Dictionary = game.yard.defense.lanes[actor.get_meta("lane")]
		var axis := patrol_origin.direction_to(Vector3(lane.end[0],0,lane.end[1]))
		actor.position = patrol_origin+axis*sin(clock*PI/105)*2
		return true
	if spec.archetype not in ["ghoul","deathclaw"] and clear and distance<=spec.range:
		if spec.archetype=="raider" and cooldown>12:
			enter("cover")
			if cover==Vector3.INF or clock%12==0:
				cover = seek_cover()
			var dest := cover if cover!=Vector3.INF else actor.position+target.direction_to(actor.position)
			var step := actor.position.direction_to(dest)*.04
			step.y = 0
			actor.move_and_collide(step)
		else:
			attack(16 if spec.archetype=="bot" else 64)
		return true
	enter("rush")
	return false


func attack(interval: int) -> void:
	enter("attack")
	var target: Vector3 = game.player.position
	target.y = actor.position.y
	if actor.position.distance_to(target)>.01:
		actor.look_at(target)
	if cooldown==0:
		game.damage(int(spec.game_damage))
		Rig.animate(actor,"attack" if spec.archetype in ["ghoul","deathclaw"] else "shoot",true,maxf(.1,float(interval-2)/60.0))
		cooldown = interval
