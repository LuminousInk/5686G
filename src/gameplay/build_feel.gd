extends RefCounted

# Weight and sound of building. Short original tones stand in wherever no local recording exists.
const RATE := 22050
const MAX_CLOUDS := 4
var clouds: Array[CPUParticles3D] = []
var yard
var voices := {}
var speaker := AudioStreamPlayer.new()


func _init(owner) -> void:
	yard = owner
	# Centered construction feedback stays dry but obeys the Effects setting.
	SoundBank.make_buses()
	speaker.bus = "SFX"
	speaker.volume_db = -9
	yard.ghost.add_child(speaker)


# [seconds, start pitch, end pitch, grit, decay]
func voice(id: String, spec: Array) -> AudioStreamWAV:
	if voices.has(id):
		return voices[id]
	var frames := int(spec[0]*RATE)
	var bytes := PackedByteArray()
	bytes.resize(frames*2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 7
	var phase := 0.0
	var dull := 0.0
	for i in frames:
		var x := float(i)/frames
		phase += TAU*lerpf(spec[1],spec[2],x)/RATE
		dull = lerpf(dull,noise.randf_range(-1,1),.35)
		var level := minf(1,i/60.0)*exp(-spec[4]*x)*(1-x)
		bytes.encode_s16(i*2,roundi(clampf((sin(phase)*(1-spec[3])+dull*spec[3])*level,-.9,.9)*32767))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = bytes
	voices[id] = wave
	return wave


func play(id: String, spec: Array) -> void:
	speaker.stream = voice(id,spec)
	speaker.play()


func tick() -> void:
	play("tick",[.05,900,700,.2,5.0])


func lift() -> void:
	play("lift",[.16,150,310,.35,3.5])


# Two flat low notes. Never the landing sound.
func refuse(why: String) -> void:
	play("refuse",[.2,118,96,.12,1.4])
	if why:
		yard.game.notify(why)


func land(body: StaticBody3D, quiet := false) -> void:
	var audio = yard.game.audio
	if not quiet:
		audio.cue("build.snap")
	if quiet or not audio.resolve_stream("build.snap",audio.slots["build.snap"]):
		play("thunk",[.24,120,52,.4,5.0])
	seat(body,0.,.025 if quiet else .055)


# The collision is already live. Show the entire plan immediately, then
# settle the visible pieces in build order over a bounded interval.
func raise(bodies: Array) -> void:
	yard.game.audio.cue("build.snap")
	play("thunk",[.24,120,52,.4,5.0])
	for i in bodies.size():
		seat(bodies[i],.14*i/maxi(1,bodies.size()-1),.07)


func seat(body: StaticBody3D, delay: float, lift_by: float) -> void:
	if VfxParts.reduced_motion():
		return
	var visual: Node3D = body.get_node("VisualRoot")
	# A repair can arrive during the kit stagger. Keep the first landing.
	if visual.has_meta("seating"):
		return
	visual.set_meta("seating",true)
	var size: Vector3 = BuildBook.SIZE[body.get_meta("piece")]
	visual.position.y = lift_by
	var tween := visual.create_tween()
	tween.tween_property(visual,"position:y",0.,.12).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(visual.remove_meta.bind("seating"))
	if body.position.y<.02:
		tween.tween_callback(puff.bind(body,Vector3.ZERO,size))


func puff(parent: Node3D, at: Vector3, size: Vector3) -> void:
	if VfxParts.reduced_motion() or parent.is_queued_for_deletion():
		return
	# A standing piece owns one patch. Destruction uses the shared yard.
	if parent!=yard and parent.has_node("WorkDust"):
		return
	# A mass repair can touch the whole settlement on one input.
	clouds = clouds.filter(is_instance_valid)
	if clouds.size()<MAX_CLOUDS:
		clouds.append(VfxParts.work_dust(parent,at+Vector3.UP*.05,size))
