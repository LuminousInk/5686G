extends RefCounted

# Short returns use the actual path to a reflecting wall and back. Longer diffuse
# energy passes through the shed bus. All buses are shared across scene reloads.
const SPEED := 343.
const ROOM := &"Depot Interior"
const BLOCKED := &"Occluded Yard"
const FAR := &"Yard Return"
var game
var bank: SoundBank
var ear := Vector3.ZERO
var overhead := false
var ceiling := 0.
var shelter := 0.
var covered := false
var reflectors: Array[Vector3] = []
var delays: Array[Dictionary] = []
var samples := 0
var cursor := 0
var probe := 0.
var next_return := 0.
var rejected := 0
var echoes := 0


func setup(session) -> void:
	game = session
	bank = game.score.bank
	if not bank.mute:
		if AudioServer.get_bus_index(ROOM)<0:
			var space := AudioEffectReverb.new()
			space.predelay_msec = 22.
			space.predelay_feedback = .16
			space.room_size = .61
			space.damping = .58
			space.hipass = .1
			space.dry = .93
			space.wet = .24
			bus(ROOM,"SFX",[space])
			bus(BLOCKED,ROOM,[filter(1570.)])
			bus(FAR,"SFX",[filter(3250.)])
		var present := false
		for i in AudioServer.get_bus_effect_count(0):
			if AudioServer.get_bus_effect(0,i) is AudioEffectHardLimiter:
				present = true
		if not present:
			var limiter := AudioEffectHardLimiter.new()
			limiter.ceiling_db = -3.
			limiter.release = .12
			AudioServer.add_bus_effect(0,limiter)
	reflectors.resize(8)
	reflectors.fill(Vector3.INF)
	game.armory.fired.connect(report)


func bus(label: StringName, target: StringName, effects: Array) -> void:
	var index := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index,label)
	AudioServer.set_bus_send(index,target)
	for effect in effects:
		AudioServer.add_bus_effect(index,effect)


func filter(hz: float) -> AudioEffectLowPassFilter:
	var effect := AudioEffectLowPassFilter.new()
	effect.cutoff_hz = hz
	effect.resonance = .36
	return effect


func hit(from: Vector3, to: Vector3) -> Dictionary:
	return game.ray(from,to,[game.player.get_rid(),game.car.get_rid()])


func tick(delta: float) -> void:
	var eye: Camera3D = game.get_viewport().get_camera_3d()
	if not eye:
		return
	var listener := eye.global_position
	if ear.distance_squared_to(listener)>36.0:
		reflectors.fill(Vector3.INF)
		delays.clear()
		probe = 0
	ear = listener
	probe -= delta
	next_return -= delta
	if probe<=0:
		probe = .083
		var top := hit(ear,ear+Vector3.UP*26.)
		overhead = not top.is_empty()
		ceiling = top.position.y if overhead else 0.
		# Two opposite body-height rays per sample, amortized over four samples.
		for i in [cursor,cursor+4]:
			var dir := Vector3.FORWARD.rotated(Vector3.UP,TAU*i/8.0)
			var wall := hit(ear,ear+dir*44)
			reflectors[i] = wall.position if wall and wall.collider is StaticBody3D else Vector3.INF
		cursor = (cursor+1)%4
		samples += 1
		var close := 0
		for point in reflectors:
			if ear.distance_squared_to(point)<81.:
				close += 1
		covered = overhead or close>=6
	shelter = lerpf(shelter,1. if overhead else 0.,1.-exp(-6.*delta))
	for i in range(delays.size()-1,-1,-1):
		var d := delays[i]
		d.wait -= delta
		if d.wait<=0:
			delays.remove_at(i)
			bank.at(d.id,d.at,d.gain,d.pitch)
			echoes += 1


func position_is_blocked(at: Vector3) -> bool:
	if ear.distance_squared_to(at)<6.25:
		return false
	var obstruction := hit(ear,at)
	if not obstruction or not obstruction.collider is StaticBody3D:
		return false
	return at.distance_squared_to(obstruction.position)>.64


func route(voice: Node, id: String) -> void:
	if id.begins_with("ui.") or id.begins_with("ambience."):
		return
	if voice is AudioStreamPlayer3D:
		if id=="shot.distant":
			voice.bus = FAR
			return
		if position_is_blocked(voice.global_position):
			voice.bus = BLOCKED
			voice.volume_db -= 9.
			rejected += 1
			return
	if covered and voice.bus==&"SFX":
		voice.bus = ROOM


func report(_target: Vector3, _kind: String) -> void:
	if next_return>0 or delays.size()>=6:
		return
	next_return = .15
	var near := Vector3.INF
	var far := Vector3.INF
	for point in reflectors:
		if not point.is_finite():
			continue
		var dist := ear.distance_to(point)
		if dist>6 and dist<ear.distance_to(near):
			near = point
		if dist<44 and (not far.is_finite() or dist>ear.distance_to(far)):
			far = point
	for point in [near,far]:
		if not point.is_finite():
			continue
		var distance := ear.distance_to(point)
		if distance<6. or (point==far and far==near):
			continue
		if point==far and near.is_finite() and distance-ear.distance_to(near)<5:
			continue
		var to_wall: Vector3 = ear.direction_to(point)
		delays.append({"wait":distance*2./SPEED,"at":point-to_wall*.18,"id":"shot.distant",
			"gain":-8.-distance*.225,"pitch":bank.takes.randf_range(.75,.88)})
