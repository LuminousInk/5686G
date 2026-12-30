class_name Score
extends Node

# What the yard sounds like: recorded cues for the game's own events, voices for the hostiles, feet on the ground,
# and music that follows the act. Everything here is optional. Without the recordings the synthesised cues still play.
const GUNS := {"ember":"shot.laser","rattler":"shot.rifle","sundog":"shot.shotgun","arcwell":"shot.laser_small","zenith":"shot.heavy"}
const CUES := {"combat.reload":"gun.release","combat.enemy_shot":"shot.rifle","combat.turret_spinup":"robot.servo","trade.cap":"caps","build.snap":"work.hammer","locomotive.no6.steam_hiss":"steam.hiss"}
const FEEL := {"ichor":"impact.flesh","brass":"brass.fall","click":"ui.click","move":"ui.tick","dry":"gun.empty","mag":"gun.reload","metal":"impact.metal","dirt":"impact.dirt","stone":"impact.stone","wood":"impact.wood","blood":"impact.flesh"}
const VOICES := {"ghoul":"ghoul","ghoul_hardened":"ghoul","raider":"human.male","raider_veteran":"human.male","heavy":"mutant","conductor":"mutant","gandy":"mutant",
	"skitter":"creature.small","stalker":"creature.medium","marauder":"creature.medium","dragoon":"creature.large","tyrant":"creature.large"}
const IDLE := {"ghoul":"ghoul.moan","human.male":"body.exertion","mutant":"mutant.idle"}
const GROUND := {"dirt":"step.gravel","stone":"step.concrete","wood":"step.wood","metal":"step.metal"}
var game
var bank: SoundBank
var stride := 0.0
var was := Vector3.ZERO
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


func gun() -> String:
	return GUNS.get(game.weapon.id,"shot.rifle")


# The older cue names, answered with recordings.
func answer(id: String, point: Variant, pitch: float) -> bool:
	var name_for: String = gun() if id=="combat.gunshot" else CUES.get(id,"")
	if name_for.is_empty() or not able(name_for):
		return false
	if point is Vector3 and id not in ["combat.gunshot","combat.reload"]:
		bank.at(name_for,point,0,pitch)
	else:
		bank.play(name_for,0,pitch)
	return true


func touch(id: String, point: Variant, gain: float) -> bool:
	var other: String = FEEL.get(id,"")
	if other.is_empty() or not able(other):
		return false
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
		bank.at(id,actor.global_position+Vector3.UP*1.4,-6 if kind=="idle" else 0,.82 if enemy in ["conductor","tyrant"] else 1.0)


func call_out(actor: Node3D, kind: String) -> void:
	if is_instance_valid(actor) and kind in ["spotted","enrage","charge","whistle","friend_down"]:
		cry(actor,"roar")


func event(id: String) -> void:
	match id:
		"bell":
			# The desktop's live gate indicators share one spatial bell with
			# free-play waves. The lightweight runtime keeps its original cue.
			if bank.acoustics:
				return
			bank.play("bell.big")
			if game.director.label!="raid_prologue":
				bank.play("siren.raid",-6)
			bank.duck(9,3)
		"wendell_relieved": bank.play("bell.hand",-2)
		"raid_410": bank.play("bell.big")


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	feet(delta)
	growl -= delta
	if growl<=0:
		growl = bank.takes.randf_range(2.2,5.5)
		var near := []
		for body in game.targets:
			if is_instance_valid(body) and body!=game.dummy and body.visible and body.has_node("Brain") and body.global_position.distance_to(game.player.global_position)<38:
				near.append(body)
		if near:
			cry(near[bank.takes.randi()%near.size()],"idle")


func feet(delta: float) -> void:
	var player: CharacterBody3D = game.player
	var at := player.global_position
	var step := Vector2(at.x-was.x,at.z-was.z).length()
	was = at
	if step>2 or (bank.acoustics and bank.acoustics.tracks_steps):
		stride = 0
	elif player.is_on_floor() and not game.car.driving:
		stride += step
		var pace := step/maxf(delta,.001)
		if stride>(2.25 if pace>6 else 1.65):
			stride = 0
			var under: Dictionary = game.ray(at+Vector3.UP*.3,at+Vector3.DOWN*.6,[player.get_rid()])
			bank.play(GROUND.get(Feel.surface(under.get("collider")),"step.gravel"),-5 if pace>6 else -10)
	# Only the nearest few hostiles are heard walking.
	for body in game.targets:
		if not is_instance_valid(body) or body.global_position.distance_to(at)>26:
			continue
		var key: int = body.get_instance_id()
		var past: Array = paces.get(key,[body.global_position,0.0])
		past[1] += past[0].distance_to(body.global_position)
		past[0] = body.global_position
		var big: bool = String(body.get_meta("enemy","")) in ["heavy","conductor","tyrant","dragoon","gandy"]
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
		return "boss" if director.label=="raid_410" or game.yard.defense.attackers.any(func(body): return is_instance_valid(body) and body.get_meta("enemy","") in ["conductor","tyrant"]) else "raid"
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
	if bank.acoustics:
		return
	bank.ambience("ambience.night" if game.director.hours.goal in ["night","small"] else "ambience.wind")
