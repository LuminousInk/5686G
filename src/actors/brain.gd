extends LimboHSM

const Rig = preload("res://actors/humanoid.gd")
var actor: CharacterBody3D
var game
var spec: Dictionary
var states := {}
var stagger := 0
var clock := 0
var cooldown := 0
var cover := Vector3.INF


func setup(body: CharacterBody3D, session, profile: Dictionary) -> void:
	actor = body
	game = session
	spec = profile
	for id in ["patrol","rush","attack","cover","stagger","dead"]:
		var state := LimboState.new()
		state.name = id
		state.call_on_enter(enter_state.bind(id))
		states[id] = state
		add_child(state)
	initial_state = states.patrol
	initialize(actor)
	set_active(true)


func enter_state(id: String) -> void:
	actor.set_meta("state",id)
	if id=="dead":
		actor.collision_layer = 0
		if actor.has_meta("rag"):
			actor.get_meta("rag").knock(&"UpperChest",actor.basis.z*20,"die")
		else:
			actor.create_tween().tween_property(actor.get_node("VisualRoot"),"rotation:x",1.53,.35)
		if actor.has_meta("lane"):
			var loot := {}
			for key in spec.drop:
				loot[key] = int(spec.drop[key])
			if game.bag.exchange(loot):
				actor.set_meta("drop",loot)
		actor.create_tween().tween_callback(actor.queue_free).set_delay(1.3)
		return
	var action := "run" if id in ["rush","cover"] else id
	Rig.animate(actor,"idle" if id=="patrol" else action)


func enter(id: String) -> void:
	if get_active_state()!=states[id]:
		change_active_state(states[id])


func hurt(remaining: int) -> void:
	if remaining<=0:
		enter("dead")
	elif spec.archetype=="hound":
		stagger = 11
		enter("stagger")
		if actor.has_meta("rag"):
			actor.get_meta("rag").stagger(&"UpperChest",actor.basis.z*7)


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
	if stagger>0:
		stagger -= 1
		return true
	var target: Vector3 = game.player.position
	var distance := actor.position.distance_to(target)
	var clear: bool = distance<=spec.sight and game.ray(actor.position+Vector3.UP,target+Vector3.UP,[actor.get_rid()]).get("collider")==game.player
	if spec.has("mounts"):
		return crew(target,distance,clear)
	if clear and distance<2.45:
		attack(60)
		return true
	if spec.archetype!="hound" and clear and distance<=spec.range:
		if spec.archetype=="skirmisher" and cooldown>12:
			enter("cover")
			if cover==Vector3.INF or clock%12==0:
				cover = seek_cover()
			var dest := cover if cover!=Vector3.INF else actor.position+target.direction_to(actor.position)
			var step := actor.position.direction_to(dest)*.04
			step.y = 0
			actor.move_and_collide(step)
		else:
			attack(20 if spec.archetype=="brute" else 64)
		return true
	enter("rush")
	return false


# Vehicles keep to the lane. Technicals fire on the move and rammers charge from the apron.
func crew(target: Vector3, distance: float, clear: bool) -> bool:
	var defense = game.yard.defense
	var arrived: bool = int(actor.get_meta("next"))>=actor.get_meta("path").size()
	if spec.archetype=="rammer":
		if clear and distance<2.9:
			attack(75)
			return true
		if arrived and clear and distance<=spec.range:
			enter("rush")
			target.y = actor.position.y
			actor.look_at(target)
			actor.move_and_collide(actor.position.direction_to(target)*spec.speed/60.0)
			return true
	else:
		gunner(target,clear and distance<=spec.range)
	return arrived or defense.queued(actor)


func gunner(target: Vector3, on_player: bool) -> void:
	var gun: Node3D = actor.get_node("VisualRoot/RoofMount")
	var piece = null if on_player else game.yard.defense.exposed(actor,gun.global_position,spec.range)
	if not on_player and piece==null:
		enter("rush")
		return
	enter("attack")
	var aim: Vector3 = (target if on_player else piece)+Vector3.UP*.8
	# Mounts point along +Z.
	gun.look_at(aim,Vector3.UP,true)
	if cooldown>0:
		return
	cooldown = 20
	game.audio.spatial("combat.gunshot",gun.global_position)
	if on_player:
		game.damage(int(spec.game_damage))
	else:
		game.yard.defense.batter(piece,int(spec.game_damage))


func attack(interval: int) -> void:
	enter("attack")
	var target: Vector3 = game.player.position
	target.y = actor.position.y
	if actor.position.distance_to(target)>.01:
		actor.look_at(target)
	if cooldown==0:
		game.damage(int(spec.game_damage))
		cooldown = interval
