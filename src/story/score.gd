class_name Score
extends Node

# What the yard sounds like: recorded cues for the game's own events, voices for the hostiles, feet on the ground,
# and music that follows the act. Everything here is optional. Without the recordings the synthesised cues still play.
const GUNS := {"ember":"shot.laser","rattler":"shot.rifle","sundog":"shot.shotgun","arcwell":"shot.laser_small","zenith":"shot.heavy"}
const CUES := {"combat.enemy_shot":"shot.rifle","combat.turret_spinup":"robot.servo","trade.cap":"caps","build.snap":"work.hammer","locomotive.no6.steam_hiss":"steam.hiss","combat.reload":"gun.reload"}
const FEEL := {"steel":"impact.sheet","blast":"explosion.small","dry":"gun.empty","mag":"gun.reload","metal":"impact.metal","tin":"impact.sheet","dirt":"impact.dirt","stone":"impact.brick","brick":"impact.brick",
	"wood":"impact.wood","blood":"impact.flesh","ichor":"impact.flesh","tick":"","head":"impact.flesh","kill":"body.land","click":"ui.click","move":"ui.tick"}
# How much of the yard each gun wakes, in decibels.
const ECHO := {"ember":-12,"rattler":-7,"sundog":0,"arcwell":-9,"zenith":3}
const VOICES := {"ghoul":"ghoul","ghoul_hardened":"ghoul","raider":"human.male","raider_veteran":"human.male","heavy":"mutant","conductor":"mutant","gandy":"mutant",
	"skitter":"creature.small","stalker":"creature.medium","marauder":"creature.medium","dragoon":"creature.large","tyrant":"creature.large",
	"sprue":"mutant","doorman":"mutant","riveter":"mutant","handler":"mutant","foreman":"mutant","rammer":"mutant","bessemer":"mutant","hound":"creature.medium"}
# How deep each one talks.
const PITCH := {"conductor":.82,"tyrant":.82,"sprue":1.28,"handler":1.14,"hound":1.12,"foreman":.92,"rammer":.76,"bessemer":.68}
const IDLE := {"ghoul":"ghoul.moan","human.male":"human.male.shout","mutant":"mutant.idle"}
var game
var bank: SoundBank
var feet_of: FootSounds
var room: Acoustics
var paces := {}
var growl := 3.0
var hold := 0.0
var clock := 0.0


func _init(session) -> void:
	game = session
	name = "Score"
	process_mode = Node.PROCESS_MODE_ALWAYS
	bank = SoundBank.new()
	add_child(bank)
	feet_of = FootSounds.new(session,bank)
	add_child(feet_of)
	room = Acoustics.new(session,bank)
	add_child(room)


func _ready() -> void:
	Squad.said.connect(call_out)
	game.story.fired.connect(event)
	game.yard.defense.raid_done.connect(func(_id): hold = 14)


# True when there is a recording to play in place of the synthesised cue.
func able(id: String) -> bool:
	if bank.mute or not bank.has(id):
		return false
	var files: Array = bank.sounds[id].get("files",[])
	return not files.is_empty() and bank.fetch(files[0])!=null


func gun(pitch := 1.0) -> String:
	if game.car.driving:
		return "shot.heavy" if pitch<.7 else "shot.machinegun"
	return GUNS.get(game.weapon.id,"shot.rifle")


# The older cue names, answered with recordings.
func answer(id: String, point: Variant, pitch: float) -> bool:
	# A hit is heard where it lands, not as a chirp in the ear.
	if id=="combat.hit_confirm":
		return able("impact.flesh")
	var name_for: String = gun(pitch) if id=="combat.gunshot" else CUES.get(id,"")
	if name_for.is_empty() or not able(name_for):
		return false
	if id=="combat.gunshot":
		bank.play(name_for)
		if name_for in ["shot.rifle","shot.shotgun","shot.heavy"]:
			bank.play("shot.snap")
		room.answer_shot(0.0 if game.car.driving else float(ECHO.get(game.weapon.id,0)))
	elif point is Vector3:
		if id=="combat.enemy_shot" and room.ear().distance_to(point)>48 and able("shot.far"):
			name_for = "shot.far"
		bank.at(name_for,point,0,pitch)
	else:
		bank.play(name_for)
	return true


# The player is struck: the blow itself, and a voice no oftener than breath allows.
func pained(hard: float, voice: bool) -> void:
	bank.play("impact.flesh",lerpf(-6,2,hard),.86)
	if voice and game.hp>0:
		bank.play("human.male.pain",lerpf(-7,0,hard))


func touch(id: String, point: Variant, gain: float) -> bool:
	if id=="tick":
		return able("impact.flesh")
	var other: String = FEEL.get(id,"")
	if id=="brass":
		other = "case.soft" if feet_of.ground() in ["dirt","ballast"] else "case.hard"
	if other.is_empty() or not able(other):
		return false
	if point is Vector3 and id in ["metal","stone","brick"] and randf()<.24:
		bank.at("impact.ricochet",point,gain)
	if point is Vector3:
		bank.at(other,point,gain)
	else:
		bank.play(other,gain)
	return true


# A hostile's own voice: pain, die, attack, roar.
func cry(actor: Node3D, kind: String) -> void:
	var enemy := String(actor.get_meta("enemy",""))
	if enemy=="security_bot":
		var says: String = {"die":"robot.die","pain":"robot.chatter","roar":"robot.start","idle":"robot.beep"}.get(kind,"")
		if says:
			bank.at(says,actor.global_position+Vector3.UP)
		return
	var line: String = VOICES.get(enemy,"")
	if line.is_empty():
		return
	var id := line+"."+kind
	if kind=="idle":
		id = IDLE.get(line,line+".idle")
	elif not bank.has(id):
		id = {"ghoul.roar":"ghoul.screech","human.male.roar":"human.male.shout","human.male.attack":"human.male.effort","creature.small.roar":"creature.small.attack"}.get(id,"")
	if id:
		bank.at(id,actor.global_position+Vector3.UP*1.4,0,PITCH.get(enemy,1.0))


func call_out(actor: Node3D, kind: String) -> void:
	if is_instance_valid(actor) and kind in ["spotted","enrage","charge","whistle","friend_down"]:
		cry(actor,"roar")


func event(id: String) -> void:
	match id:
		"bell":
			bank.play("bell.big")
			if game.director.label!="raid_prologue":
				bank.play("siren.raid",-6)
			bank.duck(9,3)
		"wendell_relieved": bank.play("bell.hand",-2)
		"raid_410": bank.play("bell.big")


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	feet()
	growl -= delta
	if growl<=0:
		growl = randf_range(2.2,5.5)
		var near := []
		for body in game.targets:
			if is_instance_valid(body) and body.visible and body.has_node("Brain") and body.global_position.distance_to(game.player.global_position)<38:
				near.append(body)
		if near:
			cry(near.pick_random(),"idle")


func feet() -> void:
	var at: Vector3 = game.player.global_position
	# Only the nearest few hostiles are heard walking.
	for body in game.targets:
		if not is_instance_valid(body) or body.global_position.distance_to(at)>26:
			continue
		var key: int = body.get_instance_id()
		var past: Array = paces.get(key,[body.global_position,0.0])
		past[1] += past[0].distance_to(body.global_position)
		past[0] = body.global_position
		var big: bool = String(body.get_meta("enemy","")) in ["heavy","conductor","tyrant","dragoon","gandy","doorman","riveter","foreman","rammer","bessemer"]
		if past[1]>(2.4 if big else 1.9):
			past[1] = 0.0
			bank.at("step.heavy" if big else "robot.step" if body.get_meta("enemy","")=="security_bot" else "step.sand",body.global_position,0 if big else -5)
		paces[key] = past
	if paces.size()>60:
		paces.clear()


func mood() -> String:
	var director = game.director
	if game.front and game.front.state=="title":
		return "title"
	if game.yard.defense.active:
		return "boss" if director.label=="raid_410" or game.yard.defense.attackers.any(func(body): return is_instance_valid(body) and body.get_meta("enemy","") in ["conductor","tyrant","bessemer"]) else "raid"
	if director.sites.live.has("road"):
		return "road"
	if director.sites.live.values().any(func(site): return site is Skirmish and site.squad and site.squad.alert):
		return "tension"
	if game.car.driving and not Thumbs.in_yard(game):
		return "road"
	if hold>0:
		return "aftermath"
	var stage: String = game.story.quests["act1_timetable"].stage
	if stage in ["held","sent","relieved"]:
		return "aftermath"
	if stage in ["last_call","send","hold","talk"]:
		return "tension"
	if not Thumbs.in_yard(game):
		return "town" if game.town.covers(game.player.global_position,25) else "wasteland"
	return "yard_night" if director.hours.goal in ["night","small","dusk"] else "yard_calm"


func _process(delta: float) -> void:
	clock -= delta
	hold = maxf(0,hold-delta)
	if clock>0:
		return
	clock = .7
	bank.music(mood(),3.0)
	bank.ambience("ambience.night" if game.director.hours.goal in ["night","small"] else "wind.yard" if able("wind.yard") else "ambience.wind")
