extends Node3D

# Exact recovered physical semaphore/bell art and authored spring timing.
# Current Defense, Arrival, Story and Score remain the only gameplay/cue owners.
# No second wave, siren, creature call, notification, or reward from this node.
signal lane_changed(index: int, state: String)
signal wave_cleared(label: String)
const Lamp := preload("plaques.gd")
const Flag := preload("res://afterstorm/workshop/semaphore.gltf")
const Bell := preload("res://afterstorm/workshop/bell.gltf")
const BRACKET := Vector3(-3.59,6.05,-16.966)
const ALARM := Color("ff3618")
const SOURCES := ["East","West","South"]
const CLEAR := "CLEAR"
const INBOUND := "INBOUND"
const CONTACT := "CONTACT"
var game
var bank: SoundBank
var blades: Array[Node3D] = []
var lamps: Array[OmniLight3D] = []
var glass: Array[StandardMaterial3D] = []
var pitch := [1.,1.,1.]
var velocity := [0.,0.,0.]
var warning := [0.,0.,0.]
var occupied := [false,false,false]
var states := [CLEAR,CLEAR,CLEAR]
var contact_counts := [0,0,0]
var inbound := [false,false,false]
var yoke: Node3D
var hammer: Node3D
var active_seen := false
var animating := false
var story_bell_received := false
var run := 0.
var sample := 0.
# Read-only witness counters; never save or alter current campaign progression.
var rings := 0
var freeplay_bells := 0
var relay_changes := 0
var clears := 0
var last_cleared_label := ""

func setup(host) -> void:
	name = "GateIndicators"
	game = host.game
	bank = game.score.bank
	for i in 3:
		var mast: Node3D = Flag.instantiate()
		mast.name = SOURCES[i]
		add_child(mast)
		if i<2:
			var post: Node3D = host.grid.boxes[1-i]
			mast.transform = post.transform*Transform3D(Basis(),Vector3(0,2.97,-.136))
			if i==1:
				mast.scale.x = -1.
		else:
			mast.position = Vector3(-2.918,6.895,-17.233)
		blades.append(mast.find_child("Blade",true,false))
		blades[i].rotation.z = -1.05
		glass.append(Lamp.lens(mast,"Lantern",ALARM))
		lamps.append(Lamp.lamp(mast,Vector3(0,.025,.605),4.92 if i<2 else 6.85,Color("ff5836")))
		lamps[i].hide()
	var bell: Node3D = Bell.instantiate()
	add_child(bell)
	bell.position = BRACKET
	bell.rotation.y = .21
	yoke = bell.find_child("Yoke",true,false)
	hammer = bell.find_child("Clapper",true,false)
	for mesh: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		mesh.layers |= Visuals.BOUNCED
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mesh.visibility_range_end = 92.
		mesh.lod_bias = .63
		if mesh.name!=&"Housing":
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.story.fired.connect(story_event)
	game.yard.defense.raid_done.connect(finished)
	reset_visuals()


func story_event(id: String) -> void:
	if id=="restored":
		reset_visuals()
	elif id=="bell" and game.yard.defense.active:
		# Director emits this synchronously after a successful authored raid,
		# Score already plays its real bell. Do not duplicate it.
		story_bell_received=true


func reset_visuals() -> void:
	active_seen=false
	animating=false
	story_bell_received=false
	run=0.
	sample=0.
	last_cleared_label=""
	for i in 3:
		occupied[i]=false
		states[i]=CLEAR
		contact_counts[i]=0
		inbound[i]=false
		warning[i]=0.
		velocity[i]=0.
		pitch[i]=1.
		move(i)
	swing(0.)


func finished(label: String) -> void:
	# Current Defense is authoritative; it waits until its actual attackers
	# AND staggered Arrival.rows are empty. No local win/reward decision.
	active_seen=false
	story_bell_received=false
	sample=0.
	clears+=1
	last_cleared_label=label
	wave_cleared.emit(label)


func ring(wave) -> void:
	active_seen=true
	animating=true
	run=0.
	sample=0.
	rings+=1
	# Genuine free-play wave has no Director story bell; preserve the original
	# spatial physical bell in that case only. Arrival owns the existing siren.
	if not game.director.acting and String(wave.label).is_empty() and not story_bell_received:
		if bank.has("bell.big"):
			bank.at("bell.big",to_global(BRACKET),1.)
			freeplay_bells+=1


func read_lanes(wave) -> void:
	var totals: Array=wave.counts() if wave.active else [0,0,0]
	var queued := [false,false,false]
	var contacts := [0,0,0]
	if wave.active:
		# Current Arrival stages queued rows before instantiating them. A lane
		# must remain occupied across that gap, but do not expose planned totals.
		for row in wave.arrival.rows:
			var row_lane:=int(row.get("lane",-1))
			if row_lane>=0 and row_lane<3:queued[row_lane]=true
		for actor in wave.attackers:
			if not is_instance_valid(actor) or not game.targets.has(actor) or not actor.visible or int(actor.get_meta("wait",0))>0:
				continue
			var actor_lane:=int(actor.get_meta("lane",-1))
			if actor_lane>=0 and actor_lane<3:contacts[actor_lane]+=1
	for i in 3:
		contact_counts[i]=contacts[i]
		inbound[i]=queued[i] or int(totals[i])>contacts[i]
		var next: String=CONTACT if contacts[i]>0 else INBOUND if inbound[i] else CLEAR
		var blocked:=next!=CLEAR
		if occupied[i]!=blocked:
			# Only the original unique localized mechanical relay cue, once per
			# physical occupancy edge. No second arrival siren or creature cry.
			bank.at("grid.relay",lamps[i].global_position,-1.,.72+.08*i)
			relay_changes+=1
		occupied[i]=blocked
		if states[i]!=next:
			states[i]=next
			lane_changed.emit(i,next)


# Optional UI owner's read-only contract. CONTACT means an actual live field
# actor, not a player's line of sight. Inbound reports existence, never the
# number of future queued bodies. Existing HUD/Arrival stay unchanged.
func lane_snapshot() -> Array[Dictionary]:
	var rows: Array[Dictionary]=[]
	for i in 3:
		rows.append({"index":i,"direction":SOURCES[i],"state":states[i],"contacts":contact_counts[i],"inbound":inbound[i]})
	return rows


func direction_summary() -> String:
	if not game.yard.defense.active:return ""
	return "W "+String(states[1])+"  S "+String(states[2])+"  E "+String(states[0])


func tick(dt: float) -> void:
	var wave=game.yard.defense
	if wave.active and not active_seen:
		ring(wave)
	elif not wave.active:
		active_seen=false
	if not wave.active and not animating:return
	run+=dt
	sample-=dt
	if sample<=0:
		sample=.093
		read_lanes(wave)
	var rolling:=false
	for i in 3:
		var here:=0. if occupied[i] else 1.
		var axis:=Feel.spring(Vector2(pitch[i]-here,velocity[i]),119.,13.3,minf(.05,dt))
		pitch[i]=here+axis.x
		velocity[i]=axis.y
		warning[i]=move_toward(warning[i],1.-here,dt*(6.8 if occupied[i] else 2.9))
		move(i)
		rolling=rolling or absf(axis.x)+absf(axis.y)>.001 or warning[i]>0.
	if run<4.5:swing(run)
	else:
		swing(0.)
		if not rolling and not wave.active:animating=false


func move(i: int) -> void:
	blades[i].rotation.z=-1.05*pitch[i]
	var power:float=warning[i]
	# This setting existed in the historical branch, not current GameSettings.
	# Steady red is the deliberate safe current default; only a real explicit
	# setting may restore the original pulsing.
	if GameSettings.book.has("lightning") and GameSettings.value("lightning")>=.5:
		power*=1.-.455*pow(.5-.5*cos(5.35*run+i*.58),2.)
	glass[i].emission_energy_multiplier=.012+power*9.2
	lamps[i].light_energy=1.78*power
	lamps[i].visible=power>.01


func swing(t: float) -> void:
	var pull:=smoothstep(0.,.15,t)*exp(-1.19*maxf(0.,t-1.12))
	yoke.rotation.z=.58*sin(7.94*t)*pull
	hammer.rotation.z=yoke.rotation.z+.52*sin(7.94*t-1.45)*pull
