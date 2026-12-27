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
# Ticks from the start of a swing or a raised rifle to the hit, matched to each clip.
const WINDUP := {"raider":26,"ghoul":28,"bot":0}
# The authored run covers its own ground at this speed.
const WALKER := 2.57
const CORPSE := 8.0
# Ticks each authored swing lasts.
const LENGTH := {"raider":72,"ghoul":60}
var windup := -1
# A raider holds its ground for three shots, then runs for new cover.
var volley := 0
var relocate := 0
var flash: Node3D
var flash_until := 0
var melee := false
# What Creatures knows about this body. Empty for people and bots.
var form := {}
var reach := 2.45
var bulk := 0.0
# Health at which a beast next reels.
var brink := 0


func setup(body: CharacterBody3D, session, profile: Dictionary) -> void:
	actor = body
	game = session
	spec = profile
	melee = spec.archetype in ["ghoul","beast"]
	form = Creatures.form(spec.id)
	reach = form.get("reach",reach)
	bulk = form.get("bulk",0.0)
	brink = int(spec.max_hp)*3/4
	patrol_origin = body.position
	for id in ["patrol","rush","attack","cover","stagger","dead"]:
		var state := LimboState.new()
		state.name = id
		state.call_on_enter(enter_state.bind(id))
		states[id] = state
		add_child(state)
	initial_state = states.patrol
	flash = actor.get_node_or_null("VisualRoot/Flash")
	initialize(actor)
	set_active(true)


func enter_state(id: String) -> void:
	actor.set_meta("state",id)
	if id=="dead":
		actor.collision_layer = 0
		if actor.has_meta("rag"):
			fall()
		elif spec.archetype=="bot" and ResourceLoader.exists(spec.mesh_path):
			Rig.animate(actor,"die")
		elif form.has("die"):
			Rig.animate(actor,form.die)
		else:
			actor.create_tween().tween_property(actor.get_node("VisualRoot"),"rotation:x",1.53,.35)
		if actor.has_meta("lane"):
			var loot := {}
			for key in spec.drop:
				loot[key] = int(spec.drop[key])
			if game.bag.exchange(loot):
				actor.set_meta("drop",loot)
		actor.create_tween().tween_callback(actor.queue_free).set_delay(CORPSE)
		return
	# Hold ready between swings; the swing itself starts in attack().
	var action: String = {"rush":"run","cover":"run","patrol":"idle","attack":"idle"}.get(id,id)
	if id!="attack":
		windup = -1
	Rig.animate(actor,action,false,spec.speed/form.get("stride",WALKER) if action=="run" else 1.0)


# The blow carries the head and chest furthest and leaves the feet behind, so the body goes over backwards.
func fall() -> void:
	var rag: ActiveRagdoll = actor.get_meta("rag")
	var away: Vector3 = game.player.position.direction_to(actor.position)
	away.y = 0
	rag.knock(&"UpperChest",away.normalized()*18,"die",away.normalized()*.5)
	for body: PhysicalBone3D in rag.bones.values():
		body.linear_velocity += away.normalized()*maxf(0,body.global_position.y-actor.global_position.y)*2.1


func enter(id: String) -> void:
	if get_active_state()!=states[id]:
		change_active_state(states[id])


func hurt(remaining: int) -> void:
	HitReact.play(actor,game,remaining,actor.has_meta("rag") or bulk>0)
	if remaining<=0:
		enter("dead")
	elif spec.archetype=="ghoul" or (spec.archetype=="beast" and not bulk):
		stagger = 11
		# A second hit mid-flinch starts the flinch over.
		if get_active_state()==states.stagger:
			Rig.animate(actor,"stagger",true)
		enter("stagger")
		if actor.has_meta("rag"):
			actor.get_meta("rag").stagger(&"UpperChest",actor.basis.z*9)
	elif spec.archetype=="beast":
		# Small hits do nothing. Each lost quarter of its health makes it reel.
		if remaining<=brink:
			while brink>=remaining:
				brink -= maxi(1,int(spec.max_hp)/4)
			stagger = 40
			enter("stagger")
	elif actor.has_meta("rag"):
		# Tougher bodies keep fighting but still take the blow.
		actor.get_meta("rag").stagger(&"UpperChest",actor.basis.z*5)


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
	if flash and cooldown<flash_until:
		flash.hide()
	if stagger>0:
		stagger -= 1
		return true
	var target: Vector3 = game.player.position
	var distance := actor.position.distance_to(target)
	var clear: bool = distance<=spec.sight and game.ray(actor.position+Vector3.UP,target+Vector3.UP,[actor.get_rid()]).get("collider")==game.player
	if clear and distance<reach:
		attack(60)
		return true
	if spec.archetype=="bot" and not clear and clock<105:
		enter("patrol")
		var lane: Dictionary = game.yard.defense.lanes[actor.get_meta("lane")]
		var axis := patrol_origin.direction_to(Vector3(lane.end[0],0,lane.end[1]))
		actor.position = patrol_origin+axis*sin(clock*PI/105)*2
		return true
	if not melee and clear and distance<=spec.range:
		# Nobody turns their back on a rifle at arm's length.
		if relocate>0 and distance>5.5:
			relocate -= 1
			enter("cover")
			if cover==Vector3.INF or clock%12==0:
				cover = seek_cover()
			var dest := cover if cover!=Vector3.INF else actor.position+target.direction_to(actor.position)
			face(dest)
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
	face(target)
	if windup>0:
		windup -= 1
	elif windup<0 and cooldown==0:
		windup = form.get("windup",WINDUP.get(spec.archetype,0))
		if windup and not form.has("muzzle"):
			swing()
	if windup!=0:
		return
	windup = -1
	if form.has("muzzle") or spec.archetype=="bot":
		swing()
	# Let each swing finish before the next one starts.
	cooldown = maxi(interval,form.get("length",LENGTH.get(spec.archetype,0)))-int(form.get("windup",WINDUP.get(spec.archetype,0)))
	game.damage(int(spec.game_damage))
	volley += 1
	if spec.archetype=="raider" and volley%3==0:
		relocate = 80
		cover = Vector3.INF
	if flash:
		flash.rotation.z = randf()*PI
		flash.show()
		flash_until = cooldown-3
		game.audio.spatial("combat.enemy_shot",flash.global_position)


# A beast leads with one claw, then the other.
func swing() -> void:
	Rig.animate(actor,"attack2" if spec.archetype=="beast" and volley%2 else "attack",true,form.get("swing",1.0))


# Turn at a person's pace instead of snapping.
func face(point: Vector3) -> void:
	var way := point-actor.position
	if Vector2(way.x,way.z).length()>.01:
		actor.rotation.y = rotate_toward(actor.rotation.y,atan2(-way.x,-way.z),.07 if bulk else .13)
