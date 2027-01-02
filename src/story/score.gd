class_name Score
extends Node

# What the yard sounds like: recorded cues for the game's own events, voices for the hostiles, feet on the ground,
# and music that follows the act. Everything here is optional. Without the recordings the synthesised cues still play.
const WatchPrefs = preload("res://first_watch/ui/preferences.gd")
const GUNS := {"ember":"shot.laser","rattler":"shot.rifle","sundog":"shot.shotgun","arcwell":"shot.laser_small","zenith":"shot.heavy"}
const CUES := {"combat.enemy_shot":"shot.rifle","combat.turret_spinup":"robot.servo","trade.cap":"caps","build.snap":"work.hammer","locomotive.no6.steam_hiss":"steam.hiss","combat.reload":"gun.reload"}
const FEEL := {"steel":"impact.sheet","blast":"explosion.small","dry":"gun.empty","mag":"gun.reload","metal":"impact.metal","tin":"impact.sheet","dirt":"impact.dirt","stone":"impact.brick","brick":"impact.brick",
	"wood":"impact.wood","blood":"impact.flesh","ichor":"impact.flesh","tick":"","head":"impact.flesh","kill":"body.land","click":"ui.click","move":"ui.tick"}
# How much of the yard each gun wakes, in decibels.
const ECHO := {"ember":-12,"rattler":-7,"sundog":0,"arcwell":-9,"zenith":3}
const VOICES := {"ghoul":"ghoul","ghoul_hardened":"ghoul","raider":"human.male","raider_veteran":"human.male","heavy":"mutant","conductor":"mutant","gandy":"mutant",
	"radroach":"creature.small","skitter":"creature.small","stalker":"creature.medium","marauder":"creature.medium","dragoon":"creature.large","tyrant":"creature.large"}
# How deep each one talks.
const PITCH := {"conductor":.82,"tyrant":.82}
const IDLE := {"ghoul":"ghoul.moan","human.male":"human.male.shout","mutant":"mutant.idle"}
var game
var bank: SoundBank
var feet_of: FootSounds
var room: Acoustics
var paces := {}
var growl := 3.0
var hold := 0.0
var clock := 0.0


# Opening movie/card owns only the audio streams this Score normally schedules.
# No shared bus gains, mute settings, speech/UI cues or source resources changed.
var convoy_cinematic_audio_active := false
var convoy_cinematic_owned: Array[Dictionary] = []
var convoy_cinematic_music_fade: Tween


func set_convoy_cinematic_audio(active: bool) -> void:
	if active==convoy_cinematic_audio_active:
		return
	convoy_cinematic_audio_active = active
	if active:
		# Stop the .7-second environmental scheduler before the film starts.
		# Preserve an already-playing source and its existing pause authority.
		if is_instance_valid(game.watch) and is_instance_valid(game.watch.host):
			convoy_cinematic_park(game.watch.host.get("wind"))
		if is_instance_valid(bank):
			for child in bank.get_children():
				if child is AudioStreamPlayer and child.has_meta("id") and child.bus in [&"Air",&"Ambience"]:
					convoy_cinematic_park(child)
			for deck_player in bank.decks:
				convoy_cinematic_park(deck_player)
			if bank.fading and bank.fading.is_valid() and bank.fading.is_running():
				convoy_cinematic_music_fade = bank.fading
				convoy_cinematic_music_fade.pause()
		if is_instance_valid(room):
			convoy_cinematic_park(room.shed_wind)
		# Normally no front exists during First Watch. If a real front does
		# already exist, park its exact extant beds, not its clock or weather.
		if is_instance_valid(game.storm):
			for part in game.storm.parts:
				if part is StormSound:
					for stream_player in part.beds.values():
						convoy_cinematic_park(stream_player)
	else:
		for row: Dictionary in convoy_cinematic_owned:
			var ref: WeakRef = row["node"]
			var source = ref.get_ref()
			if is_instance_valid(source) and source.stream==row["stream"] and source.stream_paused:
				source.stream_paused = false
		convoy_cinematic_owned.clear()
		if convoy_cinematic_music_fade and convoy_cinematic_music_fade.is_valid() and is_instance_valid(bank) and bank.fading==convoy_cinematic_music_fade:
			convoy_cinematic_music_fade.play()
		convoy_cinematic_music_fade = null
		# Ordinary current mood/bed selection resumes on its next real tick.
		clock = 0.0


func convoy_cinematic_park(source) -> void:
	if not is_instance_valid(source) or not (source is AudioStreamPlayer or source is AudioStreamPlayer3D):
		return
	if source.stream==null or not source.playing or source.stream_paused:
		return
	convoy_cinematic_owned.append({"node":weakref(source),"stream":source.stream})
	source.stream_paused = true


func _exit_tree() -> void:
	# Host wind belongs to the enclosing beta scene; release our exact hold
	# even if the Game disappears before its opening callback completes.
	set_convoy_cinematic_audio(false)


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
	return not bank.mute and not bank.installed_recordings(id).is_empty()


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


func touch(id: String, point: Variant, gain: float, pitch := 1.0) -> bool:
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
		bank.at(other,point,gain,pitch)
	else:
		bank.play(other,gain,pitch)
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
			# Defense.begin already invokes Arrival.herald on every accepted
			# raid, including the prologue and free-play. That owns the one
			# real siren. A story bell adds only the distinct bell and duck.
			bank.play("bell.big")
			bank.duck(9,3)
		"wendell_relieved": bank.play("bell.hand",-2)
		"raid_410": bank.play("bell.big")
		"quest:triage_case":
			# Only the accepted story edge, never the raw fixture-use event.
			# Reuse the ordinary pickup cue and active Watch's audio preference.
			if is_instance_valid(game.watch) and game.convoy.active():
				game.watch.cue("salvage")
			elif able("pickup"):
				bank.play("pickup")
		"quest:air_mast":
			dead_air_contact()
		"quest:inez_dallas_receiver_read","quest:inez_stockyards_files_read":
			# The actual retained dispatch or auction file has been read.
			# A paper record, not a live radio transmission or rescue result.
			var watch_active: bool = is_instance_valid(game.watch) and game.convoy.active()
			if able("paper") and (not watch_active or WatchPrefs.options.cues!=0):
				bank.play("paper",-6.0 if watch_active and WatchPrefs.options.cues==1 else 0.0)
		"quest:inez_radio_record","quest:inez_relay_record":
			# Written clues are logged only after their real story edges commit.
			if is_instance_valid(game.watch) and game.convoy.active():
				game.watch.cue("log")
			elif able("paper"):
				bank.play("paper")
	faction_reward(id)


# The accepted Dead Air repair fires before Fixtures' deferred refresh
# removes the used crystal box. Put the original mechanical switch at
# that actual body, not at an invented transmitter coordinate or the ear.
func dead_air_contact() -> void:
	var watch_active: bool = is_instance_valid(game.watch) and game.convoy.active()
	if watch_active and not WatchPrefs.options.cues:
		return
	var mast: Node3D = game.fixtures.here.get("radio_mast") if is_instance_valid(game.fixtures) else null
	if able("speaker.click") and is_instance_valid(mast) and mast.is_inside_tree() and mast.get_meta("fixture","")=="radio_mast" and mast.global_position.is_finite():
		var gain := -6.0 if watch_active and WatchPrefs.options.cues==1 else 0.0
		bank.at("speaker.click",mast.global_position+Vector3.UP*.75,gain)
	elif watch_active:
		game.watch.cue("radio")
	elif able("speaker.click"):
		bank.play("speaker.click")


# A real accepted quest edge has already applied the authored standing delta.
# Use the existing caption/news queue and one original short interface cue,
# never another reward, a fake voiced faction, or a save-time replay.
func faction_reward(event: String) -> void:
	if not event.begins_with("quest:") or not is_instance_valid(game.story) or not is_instance_valid(game.news):
		return
	var id := event.trim_prefix("quest:")
	if not game.story.owners.has(id) or game.story.order.is_empty() or game.story.order.back()!=id:
		return
	var quest: String = game.story.owners[id]
	var edge: Dictionary = game.story.quests[quest].transitions[id]
	var changes: Dictionary = edge.reward.reputation
	var rows := PackedStringArray()
	var gained := false
	for faction: String in changes:
		var amount := int(changes[faction])
		if amount==0:
			continue
		gained = gained or amount>0
		rows.append("%s %s%d" % [StoryWords.FAITH.get(faction,faction.capitalize()),"+" if amount>0 else "−",absi(amount)])
	if rows.is_empty():
		return
	game.news.say("Standing"," · ".join(rows))
	if is_instance_valid(game.watch) and game.convoy.active():
		# These existing Watch cues honor the player's Off/Soft/Full setting.
		game.watch.cue("diagnostic" if gained else "discover")
	else:
		var sound := "ui.confirm" if gained else "ui.tick"
		if able(sound):
			bank.play(sound)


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
	for body in game.targets:
		if not is_instance_valid(body) or not body is CharacterBody3D or body.has_meta("road"):
			continue
		var key: int = body.get_instance_id()
		if not body.is_visible_in_tree() or body.global_position.distance_squared_to(at)>26*26:
			paces.erase(key)
			continue
		var pos: Vector3 = body.global_position
		var past: Array = paces.get(key,[pos,0.0])
		var travel: Vector3 = pos-past[0]
		# Streaming or a teleport is not a stride. Ignore vertical motion.
		past[1] = 0.0 if travel.length_squared()>9 else past[1]+Vector2(travel.x,travel.z).length()
		past[0] = pos
		var enemy := String(body.get_meta("enemy",""))
		var big := enemy in ["heavy","conductor","tyrant","dragoon","gandy"]
		if past[1]>(2.4 if big else 1.9):
			past[1] = 0.0
			if not bank.mute:
				footfall(body,big,enemy=="security_bot")
		paces[key] = past
	if paces.size()>60:
		paces.clear()


# Only cast when a nearby actor completes a stride. Share the player's
# ground classifier and keep the heavy/robot gait where it is installed.
func footfall(body: CharacterBody3D, big: bool, robot: bool) -> void:
	var pos := body.global_position
	var hit: Dictionary = game.ray(pos+Vector3.UP*.3,pos+Vector3.DOWN*.6,[body.get_rid(),game.player.get_rid()])
	if hit.is_empty():
		return
	var material := YardSurfaces.ground(hit.collider,hit.position,hit.normal)
	var cue: String = YardSurfaces.FEET.get(material,"step.dirt")
	if big and able("step.heavy"):
		cue = "step.heavy"
	elif robot and able("robot.step"):
		cue = "robot.step"
	elif not able(cue):
		cue = {"step.dirt":"step.sand","step.plank":"step.wood","step.ballast":"step.gravel","step.brick":"step.concrete"}.get(cue,cue)
	bank.at(cue,hit.position,0 if cue=="step.heavy" else -5)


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
	if convoy_cinematic_audio_active:
		return
	clock -= delta
	hold = maxf(0,hold-delta)
	if clock>0:
		return
	clock = .7
	bank.music(mood(),3.0)
	ambience(game.director.hours.goal in ["night","small"])


# Only the actual exterior Hollow region and fully published Eden sector.
# Match the same location and region function used by Corridor itself;
# a nearby prefetched sector never changes the listener's environment.
func eden_ambience() -> bool:
	var world = game.corridor
	if not is_instance_valid(world) or not world.active or not is_instance_valid(world.daylight) or not world.sectors.loaded.has("eden") or world.sectors.building.has("eden"):
		return false
	var sector: Node3D = world.sectors.loaded.eden
	if not is_instance_valid(sector) or not sector.is_inside_tree():
		return false
	var at: Vector3 = game.car.position if game.car.driving else game.player.position
	return world.director.region(at)=="hollow"


func ambience(night: bool) -> void:
	if convoy_cinematic_audio_active:
		return
	# A real storm wind bed (original or exact recorded fallback) owns
	# the atmosphere until the front clears. No duplicated wind or night
	# crickets under the actual haboob.
	var storm_wind := false
	if is_instance_valid(game.storm) and game.storm.phase not in [Weather.Phase.CALM,Weather.Phase.WASHED]:
		for part in game.storm.parts:
			if is_instance_valid(part) and part is StormSound and part.beds.has("wind"):
				storm_wind = is_instance_valid(part.beds.wind) and part.beds.wind.playing
				break
	var eden := eden_ambience()
	var dedicated := false
	if is_instance_valid(game.corridor) and is_instance_valid(game.corridor.director) and game.corridor.director.current=="hollow":
		var local_bed: AudioStreamPlayer = game.corridor.director.ambient
		dedicated = is_instance_valid(local_bed) and (local_bed.playing or local_bed.stream_paused) and local_bed.stream!=null and local_bed.stream.resource_path=="res://archive/ambient/hollow.ogg"
		# A real storm owns the air, including over a restored dedicated
		# Hollow stem. This particular player belongs to BiomeDirector.
		if dedicated:
			local_bed.stream_paused = storm_wind
	var id := ""
	if storm_wind or dedicated:
		pass # The actual region/storm owns the single atmospheric bed.
	elif eden and able("ambience.night"):
		# Eden's insects are a genuine existing CC0 recording. Keep this
		# distinct quiet bed in the woods, not a second loop over wind.
		id = "ambience.night"
	elif night and able("ambience.night"):
		id = "ambience.night"
	elif able("wind.yard"):
		id = "wind.yard"
	elif able("ambience.wind"):
		id = "ambience.wind"
	bank.ambience(id)
	# First Watch already supplies a looping wind when recordings are absent.
	# Let roofs and speech affect that same player, never layer it over a bed.
	if is_instance_valid(game.watch) and is_instance_valid(game.watch.host):
		var engine := game.watch.host.get("engine") as AudioStreamPlayer
		if engine:
			engine.bus = "World"
		var wind := game.watch.host.get("wind") as AudioStreamPlayer
		if wind:
			wind.bus = "Air"
			wind.stream_paused = storm_wind or dedicated or not id.is_empty()
