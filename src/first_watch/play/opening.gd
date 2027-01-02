extends RefCounted

# First watch. Medical cues are clocked. The first report has two answers,
# a physical handoff and a power switch. Registration owns a draft until sign.
const ConvoyIntro = preload("res://first_watch/play/convoy_intro.gd")
const Treatment = preload("res://first_watch/stage/treatment.gd")
const Commission = preload("res://first_watch/play/commission.gd")
const Prefs = preload("res://first_watch/ui/preferences.gd")
const MEDICAL := [[.54,3.19,"wake"],[3.41,7.19,"rib"],[7.34,9.22,"breath"],
	[12.04,14.24,"tray"],[16.29,19.56,"sew"],[20.53,24.49,"fire"]]
const RESCUE := {"survivors":"Who else made it?","yard":"Where did you take me?"}
var w
var phase := ""
var time := .0
var ward: Treatment
var intro: ConvoyIntro
var intro_failed := false
var line := ""
var queue := []
var remain := .0
var breathed := false
var draft := {}


func setup(director) -> void:
	w = director
	w.creator.signed.connect(sign_record)
	w.creator.leave.connect(back_to_switch)


func begin() -> bool:
	w.freeze()
	if ConvoyIntro.requested():
		if is_instance_valid(w.game.score):
			w.game.score.set_convoy_cinematic_audio(true)
		intro = ConvoyIntro.new()
		phase = "convoy_movie"
		if not intro.open(w.layer,w.sub,_intro_finished):
			intro_failed = true
			close_intro()
			return false
		w.sub.speak("","","Skip cinematic")
	else:
		_begin_treatment()
	return true


func _intro_finished() -> void:
	_intro_action("finished")


func _intro_action(action: String) -> void:
	var next := ConvoyIntro.next_phase(phase,action)
	if next==phase:
		return
	phase = next
	if phase=="convoy_card":
		intro.card()
		w.sub.speak("","","Continue")
	elif phase=="treatment":
		close_intro()
		w.sub.hide()
		_begin_treatment()


func park_intro(paused: bool) -> void:
	if intro:
		intro.park(paused)


func close_intro() -> void:
	if intro:
		intro.close()
		intro = null
	if is_instance_valid(w) and is_instance_valid(w.game) and is_instance_valid(w.game.score):
		w.game.score.set_convoy_cinematic_audio(false)


func _begin_treatment() -> void:
	phase = "treatment"
	ward = Treatment.new()
	ward.admit(w.camp)
	time = 20.495 if Prefs.options.treatment else .0
	_ward(time)


func _ward(second: float) -> void:
	var before := time
	time = second
	if w.field_test and not breathed and time>=8.42 and time<12.0:
		time = 8.42
		if line!="wait":
			line = "wait"
			w.sub.speak("vance","Slow breath out.","Breathe out")
		ward.sample(time)
		return
	var key := ""
	for beat in MEDICAL:
		if time>=beat[0] and time<beat[1]:
			key = beat[2]
	if time>=Treatment.END:
		phase = "cot"
		w.voice.stop()
		w.sub.speak("","","Get up")
	elif key!=line or not w.sub.visible:
		line = key
		var words: String = w.book.treatment.get(line,"")
		if words:
			w.voice.say(ward.doctor,"vance_"+line,words)
		else:
			w.voice.stop()
		w.sub.speak("vance",words,"Skip treatment" if time<20.49 else "Get up")
	for beat in [[8.68,"touch"],[9.25,"lift"],[11.85,"tray"],[13.94,"stitch"],
			[15.83,"stitch"],[17.72,"stitch"],[19.23,"cloth"]]:
		if before<beat[0] and time>=beat[0]:
			w.cue(beat[1])
	ward.sample(minf(time,Treatment.END))
	if time<1.01:
		w.sub.fade = 1.-smoothstep(.05,1.,time)
		w.sub.queue_redraw()
	elif w.sub.fade:
		w.sub.fade = 0.
		w.sub.queue_redraw()


func _rise() -> void:
	phase = "rise"
	time = .0
	w.voice.stop()
	w.sub.speak("","","")
	w.cue("cloth")


func _feet() -> void:
	ward.stand(Treatment.WALK)
	ward.leave()
	ward = null
	_floor_contact()
	w.sub.fade = .0
	phase = ""
	w.back_out()
	w.overlay.appear(6.)


# The authored stand sequence puts the actual player on the actual clinic
# floor. One quiet original foot plant here bridges the camera handoff;
# a missing floor or missing matching recording stays quiet.
func _floor_contact() -> void:
	if not Prefs.options.cues or not is_instance_valid(w.game.score):
		return
	var player: FPSController = w.game.player
	var at: Vector3 = player.global_position
	var hit: Dictionary = w.game.ray(at+Vector3.UP*.3,at+Vector3.DOWN*.6,[player.get_rid()])
	var normal: Vector3 = hit.get("normal",Vector3.ZERO)
	if not hit.get("collider") or normal.y<.7:
		return
	var ground: String = YardSurfaces.ground(hit.collider,hit.position,normal)
	var id: String = YardSurfaces.FEET.get(ground,"")
	if not id.is_empty() and w.game.score.able(id):
		w.game.score.bank.play(id,-7.0-(6.0 if Prefs.options.cues==1 else 0.0),.94)


func report() -> void:
	w.freeze()
	w.portrait.meet("ticket")
	phase = "report"
	queue = ["feet","raid","loss","reply"]
	_next()


func _next() -> void:
	w.voice.stop()
	if queue.is_empty():
		if phase=="debrief":
			_end()
		else:
			phase = "give"
			time = .0
			w.portrait.hand_over()
			w.sub.speak("","","Take the TX-77")
		return
	line = queue.pop_front()
	if line=="reply":
		w.portrait.speech(false)
		w.sub.speak("ticket",w.book.report.loss,"","pause",RESCUE)
		remain = -1.
		return
	var text: String = w.book.report[line]
	w.portrait.speech(true)
	w.sub.speak("ticket",text,"Continue")
	remain = w.voice.say(w.camp.actors.ticket,"ticket_"+line,text)
	if line=="loss":
		remain += .82


func _switch() -> void:
	phase = "power"
	w.portrait.pass_at(w.portrait.GIVE)
	var copy: String = w.book.report.power
	w.sub.speak("ticket",copy,"Power on")
	w.voice.say(w.camp.actors.ticket,"ticket_power",copy)
	var device = w.portrait.device
	w.sub.switch_position = w.portrait.camera.unproject_position(device.to_global(device.KEY))


func _boot() -> void:
	w.voice.stop()
	time = 0.
	phase = "boot"
	w.cue("power")
	w.sub.speak("","","")


func _register() -> void:
	phase = "create"
	w.sub.hide()
	w.creator.open(draft,w.game.armory.weapons,w.field_test)
	w.cue("success")


func back_to_switch() -> void:
	draft = w.creator.draft.duplicate()
	w.creator.face.idle()
	w.creator.hide()
	w.portrait.boot_at(-1.)
	_switch()


func sign_record(profile: Dictionary) -> void:
	if phase!="create" or not Commission.sign_manifest(w.game,profile):
		return
	w.creator.face.idle()
	w.creator.hide()
	w.cue("seal")
	w.portrait.close()
	w.camp.sync(w.game.convoy,true)
	w.bind_stock()
	w.checkpoint()
	w.portrait.meet("ticket")
	phase = "debrief"
	queue = ["water","work","source","rest"]
	_next()


func _end() -> void:
	w.game.story.mark("heard_brief")
	w.portrait.close()
	w.back_out()
	phase = ""
	w.overlay.appear(9.)
	w.checkpoint()


func advance(id: String) -> void:
	match phase:
		"convoy_movie","convoy_card": _intro_action(id)
		"treatment":
			if line=="wait":
				breathed = true
				w.cue("breath")
			elif time<20.48:
				time = 20.53
				_ward(time)
			else:
				_rise()
		"cot": _rise()
		"report","debrief":
			if line=="reply":
				if not RESCUE.has(id):
					return
				queue = ["seven","track","yard","home","days","rank","pass"]
				if id=="yard":
					queue = ["yard","home","seven","days","rank","pass"]
			_next()
		"give": _switch()
		"power": _boot()
		"boot":
			if w.sub.cue:
				_register()


func tick(delta: float) -> void:
	match phase:
		"treatment": _ward(time+delta)
		"rise":
			time += delta
			ward.stand(time)
			w.sub.fade = smoothstep(.12,.451,time)*(1.-smoothstep(.95,1.56,time))
			w.sub.queue_redraw()
			if time>=Treatment.WALK:
				_feet()
		"report","debrief":
			if remain>0.:
				remain -= delta
				if remain<=.44:
					w.portrait.speech(false)
				if remain<=.0:
					_next()
		"give":
			time += delta
			w.portrait.pass_at(minf(time,w.portrait.GIVE))
			if time>=w.portrait.GIVE:
				_switch()
		"boot":
			# Hold the ready screen until the player explicitly registers.
			time = minf(time+delta,w.portrait.READ)
			w.portrait.boot_at(time)
			if time>1.55 and not w.sub.cue:
				w.sub.speak("","","Register")
