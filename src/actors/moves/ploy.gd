class_name Ploy
extends RefCounted

# The habits of one kind of hostile. act() decides, run() carries out a committed move phase by phase.
const KINDS := {"raider":"raider","ghoul":"ghoul","bot":"signalman","skitter":"skitter","stalker":"stalker","marauder":"marauder",
	"dragoon":"dragoon","gandy":"gandy","tyrant":"tyrant","heavy":"ironhide","conductor":"conductor",
	"sprue":"sprue","doorman":"doorman","riveter":"riveter","handler":"handler","hound":"hound","foreman":"foreman","rammer":"rammer","bessemer":"bessemer"}
# These run for the gate when their leader falls. The big ones only lose heart.
const FLIGHTY := ["sprue","handler","hound"]
var brain
var game
var body: CharacterBody3D
# Phase of the committed move, or -1. left counts its ticks down.
var step := -1
var left := 0
var rest := 0
# Share of the melee allowance and ticks between plain swings.
var weight := 1.0
var rhythm := 60
var haste := 1.0
var weave := 0.0
var pace := 1.0
var role := "push"
var can_flank := false
var next_flank := 0
var post := Vector3.INF
var gaze := 0
var hunting := false
var spin := 1.0
var home := Vector3.INF
var glint: MeshInstance3D
# Ticks left of a foreman's encouragement, and whether this one is on its way home.
var heart := 0
var bolting := false


static func of(owner) -> Ploy:
	var id: String = owner.spec.id
	var file: String = KINDS.get(id,KINDS.get(owner.spec.archetype,"ghoul"))
	var ploy: Ploy = load("res://actors/moves/%s.gd" % file).new()
	ploy.brain = owner
	ploy.game = owner.game
	ploy.body = owner.actor
	ploy.home = owner.actor.position
	ploy.spin = 1.0 if owner.eyes.serial%2 else -1.0
	ploy.begin()
	return ploy


func begin() -> void:
	pass


func act(_distance: float) -> bool:
	return false


# A chance to answer someone at arm's length before the plain swing does.
func crowded(_distance: float) -> bool:
	return false


func run() -> void:
	step = -1


# A leap came down, on something or on the ground.
func landed(_on: Object) -> void:
	step = -1


func struck(_remaining: int) -> void:
	pass


func cancel() -> void:
	step = -1
	shine(0)
	release()


func release() -> void:
	if brain.squad:
		brain.squad.give(brain)


func enrage() -> void:
	brain.rage = true
	haste = 1.2


# The horn: everyone moves quicker for a while.
func cheer(ticks: int) -> void:
	if heart==0:
		haste *= 1.25
	heart = ticks
	rest = 0


func hearten() -> void:
	if heart>0:
		heart -= 1
		if heart==0:
			haste /= 1.25


func rout() -> void:
	brain.rage = false
	if body.get_meta("enemy","") in FLIGHTY and body.has_meta("lane"):
		cancel()
		bolting = true
		haste = 1.2
		post = brain.squad.host.routes[int(body.get_meta("lane"))][0]
		body.set_meta("repath",0)
	else:
		brain.reel(70)
		brain.expose(1.5,150)


# Back the way it came. Past the gate it is somebody else's problem.
func bolt() -> void:
	brain.enter("rush")
	left += 1
	if brain.legs.go(post,1.0,.2,3.0) or left>1500 or body.position.length()>46:
		brain.leave()


func steady() -> bool:
	return true


func hold() -> void:
	if role.begins_with("flank"):
		post = Vector3.INF
	role = "hold"


func fall_back(_ticks: int) -> void:
	pass


func phase(id: int, ticks: int) -> void:
	step = id
	left = ticks


func turn(kind: String, hold: int) -> bool:
	return not brain.squad or brain.squad.take(kind,brain,weight if kind=="claws" else 1.0,hold)


# Where the host should walk this body when act() leaves it free.
func destination() -> Vector3:
	if post!=Vector3.INF:
		return post
	if brain.eyes.sees or not brain.squad:
		return brain.eyes.spot()
	if brain.squad.known==Vector3.INF:
		brain.squad.rumour()
	return brain.squad.known


# Lost him: walk the likely places, stop and look round at each.
func seek() -> bool:
	if body.has_meta("job"):
		return false
	if not brain.squad or brain.squad.fresh<brain.squad.LOST or not body.has_meta("pursuing"):
		if hunting:
			hunting = false
			post = Vector3.INF
			gaze = 0
		return false
	hunting = true
	if gaze>0:
		gaze -= 1
		brain.enter("patrol")
		body.rotation.y += sin(gaze*.07)*.028
		return true
	if post==Vector3.INF:
		post = brain.squad.search_point(brain)
		body.set_meta("repath",0)
		brain.say("search")
	elif body.position.distance_to(post)<1.4 or int(body.get_meta("next"))>=body.get_meta("path").size():
		gaze = 80
		post = Vector3.INF
		return true
	return false


# There he is. Whatever corner was next on the search can wait.
func found() -> void:
	if not hunting:
		return
	hunting = false
	gaze = 0
	# Sent round the side meanwhile: that order stands.
	if role.begins_with("flank"):
		return
	post = Vector3.INF
	body.set_meta("repath",0)


# Nobody has raised the alarm. Stand about, stroll near home, look round.
func idle() -> bool:
	if post==Vector3.INF or gaze>0:
		gaze -= 1
		brain.enter("patrol")
		body.rotation.y += sin((brain.clock+brain.eyes.serial*40)*.02)*.006
		if gaze<=0:
			gaze = 0
			var angle := randf()*TAU
			post = home+Vector3(cos(angle),0,sin(angle))*randf_range(1.5,5)
		return true
	brain.enter("rush")
	left += 1
	if brain.legs.go(post,.45,0,.8) or left>420:
		left = 0
		post = Vector3.INF
		gaze = randi_range(120,300)
	return true


# Waiting for a turn: circle the player at arm's length and more, never standing in a queue.
func circle(wide: float, speed := 1.0) -> bool:
	brain.enter("rush")
	var out: Vector3 = (body.position-brain.eyes.spot())*Vector3(1,0,1)
	var gap := out.length()
	out = out.normalized() if gap>.1 else Vector3.RIGHT
	var way := out.cross(Vector3.UP)*spin+out*clampf((wide-gap)*.5,-1,1)
	brain.legs.crowd()
	way += brain.legs.push
	var fast: float = brain.spec.speed*speed*haste
	var hit: KinematicCollision3D = brain.legs.shift(way,fast,body.position+way*3)
	if hit and hit.get_collider() is StaticBody3D and rest%30==0:
		spin = -spin
	return true


# A glint by the head: amber before a shot, red before a leap. Zero puts it out.
func shine(size: float, tint := Color("ff5a24")) -> void:
	if size<=0:
		if glint:
			glint.hide()
		return
	if not glint:
		glint = ShotFx.sprite(1,tint,3)
		body.add_child(glint)
	glint.show()
	glint.position = Vector3(0,brain.form.get("eye",brain.eyes.high),-.15-float(brain.form.get("radius",.2))*1.45)
	glint.scale = Vector3.ONE*size
	glint.mesh.material.albedo_color = tint


func flat_to(point: Vector3) -> Vector3:
	return ((point-body.position)*Vector3(1,0,1)).normalized()


# How far he will have got by then, if he keeps running. Turning beats it.
func ahead(ticks: int, share: float) -> Vector3:
	return game.player.velocity*Vector3(1,0,1)*ticks/60.0*share if brain.eyes.prey==game.player else Vector3.ZERO


# Did a leap or a charge catch the player, a friend or the truck?
func caught(on: Object, near: float) -> bool:
	var prey: Node3D = brain.eyes.prey
	return on==prey or (is_instance_valid(prey) and ((prey.position-body.position)*Vector3(1,0,1)).length()<near and absf(prey.position.y-body.position.y)<1.7)


func sound(id: String, pitch := 1.0, gain := 0.0) -> void:
	game.sounds.at(id,body.position+Vector3.UP,gain,pitch)


func hiss(pitch: float) -> void:
	game.audio.spatial("locomotive.no6.steam_hiss",body.position+Vector3.UP,pitch)
