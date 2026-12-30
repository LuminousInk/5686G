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
const CORPSE := 8.0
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


func setup(body: CharacterBody3D, session, profile: Dictionary) -> void:
	actor = body
	game = session
	spec = profile
	melee = spec.archetype in ["ghoul","beast","deathclaw"]
	form = Creatures.form(spec.id)
	reach = form.get("reach",reach)
	bulk = form.get("bulk",0.0)
	brink = int(spec.max_hp)*3/4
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
	flash = actor.get_meta("muzzle_flash") if actor.has_meta("muzzle_flash") else actor.get_node_or_null("VisualRoot/Flash")
	initialize(actor)
	set_active(true)


func enter_state(id: String) -> void:
	actor.set_meta("state",id)
	if id=="dead":
		die()
		return
	# Hold ready between swings; the swing itself starts in attack().
	if id!="attack":
		windup = -1
	show_clip({"rush":"run","cover":"run","patrol":"idle","attack":"idle"}.get(id,id))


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
	elif animator and animator.has_meta("stride") and animator.has_animation("die"):
		Rig.animate(actor,"die")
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
	actor.create_tween().tween_callback(actor.queue_free).set_delay(CORPSE)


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


# Play one of the model's own clips. Pace also carries the run at the body's real ground speed.
func show_clip(action: String, again := false, pace := 1.0) -> void:
	if animator:
		animator.speed_scale = pace
	Rig.animate(actor,action,again)


func hurt(remaining: int) -> void:
	HitReact.play(actor,game,remaining,actor.has_meta("rag") or bulk>0)
	if game.score:
		game.score.cry(actor,"die" if remaining<=0 else "pain")
	if remaining<=0:
		enter("dead")
		return
	if squad:
		squad.rouse(game.player.position)
	ploy.struck(remaining)
	# A body in the air or mid-charge keeps its course.
	if legs.airborne():
		return
	if spec.archetype in ["ghoul","deathclaw"] or (spec.archetype=="beast" and not bulk):
		reel(11)
		if actor.has_meta("rag"):
			actor.get_meta("rag").stagger(&"UpperChest",actor.basis.z*9)
	elif spec.archetype=="beast":
		# Small hits do nothing. Each lost quarter of its health makes it reel.
		if remaining<=brink:
			while brink>=remaining:
				brink -= maxi(1,int(spec.max_hp)/4)
			reel(40)
	elif actor.has_meta("rag"):
		# Tougher bodies keep fighting but still take the blow.
		actor.get_meta("rag").stagger(&"UpperChest",actor.basis.z*5)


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
	eyes.tick()
	if squad and not squad.alert:
		return ploy.idle()
	if ploy.step>=0:
		ploy.run()
		return true
	posture(Vector2.ZERO)
	if not eyes.sees and ploy.seek():
		return true
	var distance := actor.position.distance_to(eyes.spot())
	if ploy.crowded(distance):
		return true
	if eyes.sees and distance<reach:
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
	if actor.has_meta("rifle_pose"):
		actor.get_meta("rifle_pose").sight(eyes.spot()+Vector3.UP)
	if windup>0:
		windup -= 1
	elif windup<0 and cooldown==0:
		windup = form.get("windup",WINDUP.get(spec.archetype,0))
		if windup and not form.has("muzzle"):
			swing()
	if windup!=0:
		return
	windup = -1
	if (form.has("muzzle") and not actor.has_meta("rifle_pose")) or spec.archetype in ["bot","deathclaw"]:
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
	if actor.has_meta("rifle_pose"):
		actor.get_meta("rifle_pose").kick(bulk>0)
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
		game.damage(amount)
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
	if actor.has_meta("terrain_pose"):
		actor.get_meta("terrain_pose").brace = lean
		return
	# Physical bones may not be scaled, so people and ghouls only lean.
	if not actor.has_meta("rag"):
		look.scale = look.get_meta("size",Vector3.ONE)*Vector3(1+lean.y*.35,1-lean.y,1+lean.y*.35)
	if bulk or melee:
		look.rotation.x = lean.x


func say(kind: String) -> void:
	if squad:
		squad.say(self,kind)


func alive() -> bool:
	return is_instance_valid(actor) and game.targets.has(actor)
