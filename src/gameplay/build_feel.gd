extends RefCounted

# Weight and sound of building. Short original tones stand in wherever no local recording exists.
const RATE := 22050
var yard
var voices := {}
var speaker := AudioStreamPlayer.new()


func _init(owner) -> void:
	yard = owner
	if AudioServer.get_bus_index("UI")>=0:
		speaker.bus = "UI"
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
	var visual: Node3D = body.get_node("VisualRoot")
	visual.scale = Vector3(1.035,1.09,1.035)
	visual.position.y = .05
	var tween := body.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(visual,"scale",Vector3.ONE,.2)
	tween.tween_property(visual,"position:y",0.0,.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var id: String = body.get_meta("piece")
	puff(body,Vector3.ZERO,BuildBook.SIZE[id])


# A plan goes up piece by piece, each dropping into place just after the last.
func raise(bodies: Array) -> void:
	yard.game.audio.cue("build.snap")
	play("thunk",[.24,120,52,.4,5.0])
	for i in bodies.size():
		var visual: Node3D = bodies[i].get_node("VisualRoot")
		visual.hide()
		visual.position.y = .7
		var tween: Tween = bodies[i].create_tween()
		tween.tween_interval(.02+i*.05)
		tween.tween_callback(visual.show)
		tween.tween_property(visual,"position:y",0.0,.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if bodies[i].position.y<.02:
			tween.tween_callback(puff.bind(bodies[i],Vector3.ZERO,BuildBook.SIZE[bodies[i].get_meta("piece")]))


func puff(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var dust := CPUParticles3D.new()
	dust.position = at+Vector3.UP*.05
	dust.amount = 14
	dust.lifetime = .7
	dust.one_shot = true
	dust.explosiveness = .95
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(size.x*.5,.03,size.z*.5)
	dust.direction = Vector3.UP
	dust.spread = 80
	dust.initial_velocity_min = .25
	dust.initial_velocity_max = .8
	dust.gravity = Vector3(0,-.5,0)
	dust.scale_amount_min = .5
	dust.scale_amount_max = 1.2
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(.78,.68,.52,.34),Color(.78,.68,.52,0)])
	dust.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(.42,.42)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = cloud()
	quad.material = mat
	dust.mesh = quad
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(dust)
	dust.finished.connect(dust.queue_free)
	dust.emitting = true


static var soft: GradientTexture2D


static func cloud() -> GradientTexture2D:
	if not soft:
		soft = GradientTexture2D.new()
		soft.width = 32
		soft.height = 32
		soft.fill = GradientTexture2D.FILL_RADIAL
		soft.fill_from = Vector2(.5,.5)
		soft.fill_to = Vector2(1,.5)
		soft.gradient = Gradient.new()
		soft.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	return soft
