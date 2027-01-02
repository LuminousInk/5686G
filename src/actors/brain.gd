extends LimboHSM

# One hostile's head: what it sees, where its legs go and which habit of its kind is running.
# Kinds live in moves/, teamwork in squad.gd, the walk in legs.gd, eyes and ears in senses.gd.
const Rig = preload("res://actors/humanoid.gd")
var actor: CharacterBody3D
var game
var spec: Dictionary
var states := {}
var stagger := 0
var clock := 0
var cooldown := 0
# Ticks from the start of a swing or a raised rifle to the hit, matched to each clip.
const WINDUP := {"raider":26,"ghoul":28,"bot":0}
# The authored run covers its own ground at this speed.
const WALKER := 2.57
# Ticks each authored swing lasts.
const LENGTH := {"raider":72,"ghoul":60}
var windup := -1
var volley := 0
var flash: Node3D
var flash_until := 0
var melee := false
# What Creatures knows about this body. Empty for people and bots.
var form := {}
var reach := 2.45
var bulk := 0.0
# Health at which a beast next reels.
var brink := 0
var squad: Squad
var eyes: Senses
var legs: Legs
var ploy: Ploy
var animator: AnimationPlayer
# Damage taken is multiplied by this while a weakness shows.
var open := 1.0
var open_left := 0
var rage := false
var lean := Vector2.ZERO
# Last verified existing support ray, used only by the exact city ghoul visual.
var city_support_lift := 0.0
# A committed authored ghoul attack may retain its current visual clip on
# the normal patrol entry, without changing that state or its gameplay.
var keep_patrol_visual := false


func setup(body: CharacterBody3D, session, profile: Dictionary) -> void:
	actor = body
	game = session
	spec = profile
	melee = spec.archetype in ["ghoul","beast","deathclaw"]
	form = Creatures.form(spec.id)
	reach = form.get("reach",reach)
	bulk = form.get("bulk",0.0)
	brink = int(spec.max_hp)*3/4
	actor.set_meta("had",int(spec.max_hp))
	var players := actor.find_children("*","AnimationPlayer",true,false)
	animator = players[0] if players else null
	eyes = Senses.new(self)
	legs = Legs.new(self)
	ploy = Ploy.of(self)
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
	var retain := keep_patrol_visual and id=="patrol"
	keep_patrol_visual = false
	actor.set_meta("state",id)
	if id=="dead":
		die()
		return
	# Hold ready between swings; the swing itself starts in attack().
	if id!="attack":
		windup = -1
	if retain:
		return
	var stand: String = form.get("stand","idle")
	show_clip({"rush":form.get("go","run"),"cover":form.get("go","run"),"patrol":stand,"attack":stand}.get(id,id))


func die() -> void:
	actor.collision_layer = 0
	ploy.cancel()
	posture(Vector2.ZERO,1)
	if animator:
		animator.speed_scale = 1
	if actor.has_meta("rag"):
		fall()
	elif spec.archetype=="bot" and animator:
		Rig.animate(actor,"die")
	elif form.has("die"):
		Rig.animate(actor,form.die)
		thrown()
	else:
		actor.create_tween().tween_property(actor.get_node("VisualRoot"),"rotation:x",1.53,.35)
	if actor.has_meta("lane"):
		var loot := {}
		for key in spec.drop:
			loot[key] = int(spec.drop[key])
		if game.bag.exchange(loot):
			actor.set_meta("drop",loot)
	if squad:
		squad.lost(self)
	Fallen.lay(self)


# A body with one way of dying still goes where the shot sent it, light ones furthest, and never twice alike.
func thrown() -> void:
	if animator:
		animator.speed_scale = randf_range(.88,1.2)
	var away: Vector3 = game.player.position.direction_to(actor.position)*Vector3(1,0,1)
	var far: float = lerpf(1.1,.25,form.bulk)*randf_range(.7,1.2)
	var from: Vector3 = actor.position+Vector3.UP*.5
	if away.length()<.1 or game.ray(from,from+away.normalized()*(far+form.radius),legs.others()):
		return
	var to := actor.position+away.normalized()*far
	var slide := actor.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	slide.tween_property(actor,"position:x",to.x,.45)
	slide.tween_property(actor,"position:z",to.z,.45)
	slide.tween_property(actor,"rotation:y",actor.rotation.y+randf_range(-.6,.6),.45)


# The blow carries the head and chest furthest and leaves the feet behind, so the body goes over backwards.
func fall() -> void:
	var rag: ActiveRagdoll = actor.get_meta("rag")
	var away: Vector3 = game.player.position.direction_to(actor.position)
	away.y = 0
	rag.knock(&"UpperChest",away.normalized()*18,"die",away.normalized()*.5)
	for body: PhysicalBone3D in rag.bones.values():
		body.linear_velocity += away.normalized()*maxf(0,body.global_position.y-actor.global_position.y)*2.1


func enter(id: String, retain_visual := false) -> void:
	if get_active_state()!=states[id]:
		keep_patrol_visual = retain_visual and id=="patrol" and is_instance_valid(animator) and Rig.is_city_ghoul_player(actor,animator)
		change_active_state(states[id])
		keep_patrol_visual = false


# Play one of the model's own clips. Pace also carries the run at the body's real ground speed.
func show_clip(action: String, again := false, pace := 1.0) -> void:
	if animator:
		animator.speed_scale = pace
	Rig.animate(actor,action,again)


func hurt(remaining: int) -> void:
	Wounds.take(self,remaining)


func reel(ticks: int) -> void:
	stagger = maxi(stagger,ticks)
	ploy.cancel()
	# A second hit mid-flinch starts the flinch over.
	if get_active_state()==states.stagger:
		Rig.animate(actor,"stagger",true)
	enter("stagger")


# Show a weakness for a while: shots count for more.
func expose(factor: float, ticks: int) -> void:
	open = factor
	open_left = ticks


# Return true while this state owns motion. Otherwise the assault lane drives it.
func act() -> bool:
	clock += 1
	cooldown = maxi(0,cooldown-1)
	if open_left>0:
		open_left -= 1
		if open_left==0:
			open = 1.0
	if flash and cooldown<flash_until:
		flash.hide()
	if legs.airborne():
		legs.fly()
		return true
	if legs.loft or clock%4==0:
		legs.settle()
	if stagger>0:
		stagger -= 1
		posture(Vector2.ZERO)
		return true
	ploy.hearten()
	if ploy.bolting:
		ploy.bolt()
		return true
	eyes.tick()
	if squad and not squad.alert:
		return ploy.idle()
	if ploy.step>=0:
		ploy.run()
		return true
	posture(Vector2.ZERO)
	if eyes.sees:
		ploy.found()
	elif ploy.seek():
		return true
	var distance := actor.position.distance_to(eyes.spot())
	if ploy.crowded(distance):
		return true
	if eyes.sees and distance<reach:
		# Recovery owns the stance, not a new squad turn. A committed wind-up
		# retains its existing turn and follows the original timing.
		if windup<0 and cooldown>0:
			ploy.release()
			attack(ploy.rhythm)
			return true
		if windup>=0 or not squad or squad.take("claws",self,ploy.weight,90):
			attack(ploy.rhythm)
			return true
		if melee:
			return ploy.circle(reach+2.2,.8)
	if spec.archetype!="deathclaw" and ploy.act(distance):
		return true
	enter("rush")
	return false


# A swing or a point-blank shot. Neither misses inside its reach, so stepping out during the wind-up is the answer.
func attack(interval: int) -> void:
	enter("attack")
	face(eyes.spot())
	if windup>0:
		windup -= 1
	elif windup<0 and cooldown==0:
		windup = form.get("windup",WINDUP.get(spec.archetype,0))
		if windup and not form.has("muzzle"):
			swing()
	if windup!=0:
		return
	windup = -1
	if form.has("muzzle") or spec.archetype in ["bot","deathclaw"]:
		swing()
	# Let each swing finish before the next one starts.
	cooldown = maxi(interval,form.get("length",LENGTH.get(spec.archetype,0)))-int(form.get("windup",WINDUP.get(spec.archetype,0)))
	harm(eyes.prey,int(spec.game_damage))
	volley += 1
	# One blow is one turn. The next in line gets a chance before the arm comes back.
	ploy.release()
	if flash:
		bang()
	elif game.score:
		game.score.cry(actor,"attack")


func bang(pitch := 1.0) -> void:
	flash.rotation.z = randf()*PI
	flash.show()
	flash_until = maxi(0,cooldown-3)
	game.audio.spatial("combat.enemy_shot",flash.global_position,pitch)


# A beast leads with one claw, then the other.
func swing() -> void:
	show_clip("attack2" if spec.archetype=="beast" and volley%2 else "attack",true,form.get("swing",1.0))


# The player and the truck share the session's own damage. Friends of the player carry their health in meta.
func harm(body, amount: int) -> void:
	if body==null or body==game.player or body==game.car:
		game.damage(amount,actor.global_position if is_instance_valid(actor) else null)
	elif is_instance_valid(body) and body.has_meta("hp"):
		body.set_meta("hp",maxi(0,int(body.get_meta("hp"))-amount))
		Squad.struck.emit(body,amount)


# Turn at a person's pace instead of snapping.
func face(point: Vector3, rate := 0.0) -> void:
	var way := point-actor.position
	if Vector2(way.x,way.z).length()>.01:
		actor.rotation.y = rotate_toward(actor.rotation.y,atan2(-way.x,-way.z),rate if rate else .07 if bulk else .13)


# Lean (x, forward is positive) and crouch (y) tell the player what is coming.
func posture(want: Vector2, rate := .16) -> void:
	if lean==want:
		return
	lean = lean.lerp(want,rate)
	if lean.distance_to(want)<.004:
		lean = want
	var look: Node3D = actor.get_node("VisualRoot")
	# Physical bones may not be scaled, so people and ghouls only lean.
	if not actor.has_meta("rag"):
		look.scale = look.get_meta("size",Vector3.ONE)*Vector3(1+lean.y*.35,1-lean.y,1+lean.y*.35)
	if bulk or melee:
		look.rotation.x = lean.x
	# Exact alternate model child only, after the unchanged stock visual
	# posture. This never writes actor, collision, motion or animation state.
	if spec.id=="ghoul" and not actor.has_meta("rag") and is_instance_valid(animator):
		Rig.update_city_ghoul_ground(actor,animator,lean,city_support_lift)


# Arrival and Legs already own these rays. Never request a new ray or move
# the gameplay body; retain the last visual lift through authored flight.
func update_city_ghoul_support(hit: Dictionary) -> void:
	if spec.id!="ghoul" or actor.has_meta("rag") or not is_instance_valid(animator) or not Rig.is_city_ghoul_player(actor,animator):
		return
	city_support_lift=0.0
	if not hit.is_empty() and not legs.airborne():
		var at: Vector3=hit.position
		var normal: Vector3=hit.normal
		if at.is_finite() and absf(at.y-actor.global_position.y)<=.15 and Vector2(at.x-actor.global_position.x,at.z-actor.global_position.z).length()<=.01:
			city_support_lift=Rig.city_ghoul_slope_lift(normal)
	Rig.update_city_ghoul_ground(actor,animator,lean,city_support_lift)


func say(kind: String) -> void:
	if squad:
		squad.say(self,kind)


# Gone over the fence: not killed, not coming back tonight.
func leave() -> void:
	game.targets.erase(actor)
	actor.queue_free()


func alive() -> bool:
	return is_instance_valid(actor) and game.targets.has(actor)
