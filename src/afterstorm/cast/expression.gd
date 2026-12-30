extends SkeletonModifier3D

const Reflex = preload("res://afterstorm/cast/reflex.gd")
const Voice = preload("res://afterstorm/cast/voice.gd")
const Acting = preload("res://afterstorm/cast/acting.gd")
const Articulation = preload("res://afterstorm/cast/articulation.gd")

# Facial control lives above the locomotion clips and below physical reactions.
# All translations are in metres on these rigs, including the eyelids.
var joints := {}
var rest := {}
var turn := Vector2.ZERO
var clock := 0.0
var blink_at := 2.5
var look_at_time := 0.
var saccade := Vector2.ZERO
var fixation := Vector2.ZERO
var focused := false
var feral := false
var rng := RandomNumberGenerator.new()
var syllables := PackedVector3Array()
var speech := 0.0
var jaw := Vector3.ZERO
var emphasis := 0.0
var cue := 0.0
var response: Reflex
var voice: Voice
var acting: Acting
var diction: Articulation
var tongue := 0.
var release := 0.
var detail := preload("res://afterstorm/cast/detail.gd").new()


func bind(skin: Skeleton3D, offset: int, hostile: bool, actor := "") -> void:
	rng.seed = offset
	clock = rng.randf_range(0,16)
	blink_at = clock+rng.randf_range(.4,4.5)
	look_at_time = clock+rng.randf_range(.2,1.7)
	feral = hostile
	if actor in ["foreman","dealer"]:
		Articulation.prepare()
		acting = Acting.new(actor=="dealer")
	for idx in skin.get_bone_count():
		var id := String(skin.get_bone_name(idx))
		joints[id] = idx
		rest[id] = skin.get_bone_rest(idx).origin
	skin.add_child(self)


# A short jaw and lip performance driven by the current line, including rests.
# Each sample is jaw opening, mouth width, and rounding.
func say(words: String, levels := PackedFloat32Array(), hz := 50., source: AudioStreamPlayer3D = null) -> void:
	release = .09 if words.is_empty() else 0.
	voice = Voice.new(levels,hz,source) if not levels.is_empty() and hz>0 else null
	diction = null
	if voice:
		var take := Articulation.new()
		if take.bind(words,levels.size(),hz):
			diction = take
	syllables.clear()
	speech = 0
	cue = 0
	var previous := ""
	var reading := words.to_lower().replace("mr.","mister").replace("no. ","number ")
	if acting:
		acting.line(reading)
	for letter in reading:
		if letter in "'’":
			continue
		if voice and letter in " .!?…,\n—-":
			voice.boundary(syllables.size(),letter)
			previous = ""
			continue
		if letter in "aeiouy" and previous in ["a","e","i","o","u"]:
			continue
		match letter:
			"a":
				syllables.push_back(Vector3(.98,.48,0))
			"o","u","w":
				syllables.push_back(Vector3(.61,-.45,.92))
			"e","i","y":
				syllables.push_back(Vector3(.54,.88,0))
			"p","b","m":
				syllables.push_back(Vector3(.015,0,.25))
			".","!","?","…",",":
				syllables.push_back(Vector3(.14,.04,0))
				syllables.push_back(Vector3.ZERO)
				if letter!=",":
					syllables.push_back(Vector3.ZERO)
			" ":
				syllables.push_back(Vector3(.09,0,0))
			_:
				syllables.push_back(Vector3(.31,.16,.16))
		previous = letter
	syllables.push_back(Vector3.ZERO)
	if voice:
		voice.align(syllables.size()-1)
	if not words.is_empty() and not voice:
		cue = .9 if words.contains("?") else rng.randf_range(.25,.65)


func _process_modification() -> void:
	var skin := get_skeleton()
	var camera := get_viewport().get_camera_3d()
	if not skin or not camera or not skin.is_visible_in_tree() or joints.is_empty():
		return
	var dt := minf(get_process_delta_time(),.065)
	clock += dt
	if voice:
		speech = voice.tick(get_process_delta_time())*maxi(0,syllables.size()-1)
		cue = maxf(cue,voice.accent)
	else:
		speech += dt*15
	if response:
		response.pose(skin,joints,dt,focused)
	var distance := skin.global_position.distance_squared_to(camera.global_position)
	detail.fit(skin,camera,distance)
	if distance>100:
		if voice and voice.finished:
			voice = null
		cue = maxf(0,cue-dt*.84)
		jaw = Vector3.ZERO
		tongue = 0.
		emphasis = 0.
		return
	var target := skin.to_local(camera.global_position)
	var eye := skin.get_bone_global_pose(joints.LeftEye).origin
	var gap := target-eye
	var yaw := atan2(gap.x,gap.z)
	var pitch := atan2(gap.y,Vector2(gap.x,gap.z).length())
	var attend := 1.0 if focused else 1.-smoothstep(1.5,5.,gap.length())
	attend *= 1.-(smoothstep(2.4,2.98,absf(yaw)) if focused else smoothstep(.97,1.53,absf(yaw)))
	if response and not focused:
		attend *= 1.-response.attention
	var desired := Vector2(clampf(yaw,-.74,.74),clampf(pitch,-.36,.35))*attend
	turn = turn.lerp(desired,1.-exp(-dt*5.8))
	var flutter := sin(clock*2.13)*.018+sin(clock*1.23)*.014
	if clock>blink_at+.18:
		blink_at = clock+rng.randf_range(2.4,6.0)
	if clock>look_at_time:
		# Change fixation between the listener's eyes. A short glance at
		# the mouth breaks a stare without drifting away from their face.
		var mouth := focused and rng.randf()<.19
		fixation = Vector2(0,-.082) if mouth else Vector2(.024 if rng.randf()<.5 else -.024,rng.randf_range(-.008,.012))
		look_at_time = clock+(rng.randf_range(.18,.43) if mouth else rng.randf_range(.62,1.86))
	saccade = saccade.lerp(fixation,1.-exp(-dt*42.))
	var shut := smoothstep(blink_at,blink_at+.055,clock)*(1.-smoothstep(blink_at+.065,blink_at+.17,clock))
	var offset := saccade
	var gesture := Vector3.ZERO
	var face := Vector4.ZERO
	if acting:
		var at := speech/maxi(1,syllables.size()-1)
		if voice:
			at = voice.cursor*voice.rate/maxi(1,voice.frames.size()-1)
		acting.pace(voice.gesture_rate() if voice else 1.,focused,at>=1.)
		acting.tick(dt,at,focused)
		offset += acting.glance*minf(gap.length(),2.3)
		gesture = acting.nod
		face = acting.attitude
		shut = maxf(shut,acting.blink)
	# Keep a listener's eyes on the speaker even while the underlying clip looks away.
	var head: Transform3D = skin.get_bone_global_pose(joints.Head)
	var facing := head.basis.z
	var wander := atan2(facing.x,facing.z)
	var correction := clampf(turn.x*.74-wander*attend,-.62,.62)
	var listen := -.016*sin(clock*4.1)*attend+emphasis*.036
	var pitch_error := clampf(asin(clampf(facing.y,-1.,1.))+.151,-.29,.29)
	_rotate(skin,"Neck",Vector3(-turn.y*.22,correction*.37,0)+gesture*.28)
	_rotate(skin,"Head",Vector3(-turn.y*.45+listen+pitch_error*attend*.5,correction*.63+flutter,.009*cos(clock*1.85))+gesture*.72)
	var sample := Vector3.ZERO
	var lift := 0.
	var press := 0.
	if voice and diction:
		var mouth := diction.pose(voice.cursor,voice.amplitude)
		sample = Vector3(mouth.x,mouth.y,mouth.z)
		lift = mouth.w
		press = diction.press
	elif int(speech)<syllables.size():
		sample = syllables[int(speech)]
		if int(speech)+1<syllables.size():
			# Start rounding before the vowel. The jaw closes slightly later.
			var next := syllables[int(speech)+1]
			var anticipate := smoothstep(.41,.96,fmod(speech,1.))
			sample.z = lerpf(sample.z,next.z,anticipate*.78)
			sample.y = lerpf(sample.y,next.y,anticipate*.52)
	if voice:
		if not diction:
			if sample.x>.1:
				sample.x = minf(1.,.23+sample.x*.94)
			sample *= voice.amplitude
		if voice.finished:
			voice = null
			diction = null
	var jaw_speed := 58. if (diction and sample.x<.02) or release>0. else 36. if voice else 21.
	release = maxf(0.,release-dt)
	jaw = jaw.lerp(sample,1.-exp(-dt*jaw_speed))
	tongue = lerpf(tongue,lift,1.-exp(-dt*48.))
	emphasis = lerpf(emphasis,cue,1.-exp(-dt*8))
	cue = maxf(0,cue-dt*.84)
	var open := jaw.x*.165+(.102+.03*cos(clock*7) if feral else .004)
	_rotate(skin,"Jaw",Vector3(open,0,0))
	var dental := maxf(0.,-tongue)
	var reveal := .0029*jaw.x+.0016*maxf(0.,jaw.y)+.0024*dental-.00031*press
	_shift(skin,"MTongue",Vector3(0,.0018,-.0072)*maxf(0.,tongue))
	_shift(skin,"MUpperLip",Vector3(0,reveal,.0038*jaw.z))
	_shift(skin,"MBottomLip",Vector3(0,.0035*jaw.z-.0016*dental,.0018*jaw.x-.0019*dental-.0005*press))
	_shift(skin,"MMiddleEyebrow",Vector3(0,.0027*emphasis+.0035*face.x-.0022*face.y,0))
	for side: String in ["L","R"]:
		var sign_side := 1. if side=="L" else -1.
		var one_sided := sign_side*face.w
		var smile := face.z*(1.+.46*one_sided)
		var cheek := maxf(0.,smile)
		var narrow := (.72*face.y+.61*cheek)*(1.-shut)
		var socket := "LeftEye" if side=="L" else "RightEye"
		_fixate(skin,joints[socket],target+Vector3(offset.x,offset.y,0),attend)
		_shift(skin,side+"EyeBlinkTop",Vector3(0,-.0118*shut-.0017*narrow,.0006*shut))
		_shift(skin,side+"EyeBlinkBottom",Vector3(0,.0044*shut+.0024*narrow,.0009*shut))
		var raise := -.003 if feral else (.0037+.00068*sign_side)*emphasis+.0005*sin(clock*3)
		var inner := .0039*face.x-.0028*face.y+.002*one_sided
		_shift(skin,side+"InnerEyebrow",Vector3(-sign_side*.0026*face.y,raise+inner,0))
		_shift(skin,side+"OuterEyebrow",Vector3(0,raise*.64+.004*one_sided-.0016*face.y,0))
		_shift(skin,side+"Upperlip",Vector3(sign_side*jaw.y*.002,.76*reveal,.003*jaw.z))
		_shift(skin,side+"MouthBottom",Vector3(sign_side*jaw.y*.001,.003*jaw.z,.002*jaw.x))
		_shift(skin,side+"Caninus",Vector3(0,.0011*jaw.y+.0025*smile,.001*jaw.z))
		_shift(skin,side+"Cheek",Vector3(sign_side*.0009*jaw.x,.002*jaw.y+.001*shut+.0041*cheek,.001*cheek))
		_shift(skin,side+"Masseter",Vector3(-sign_side*.001*jaw.x,-.004*jaw.x,0))
		var pull := Vector3(sign_side*.0024*smile,.005*smile,-.0015*cheek)
		_shift(skin,side+"MouthCorner",Vector3(.004*sign_side*jaw.y,.002*jaw.y,.003*jaw.z)+pull)


func _fixate(skin: Skeleton3D, idx: int, at: Vector3, weight: float) -> void:
	if weight<=0.:
		return
	# The local Y of each globe is its optical axis. Solve independently
	# after the nod and shoulder motion so convergence survives both.
	var socket := skin.get_bone_global_pose(idx)
	var axis := socket.basis.y.normalized()
	var toward := socket.origin.direction_to(at)
	if toward.is_zero_approx() or axis.dot(toward)<-.72:
		return
	var change := Quaternion(axis,toward)
	var factor := clampf(.42/maxf(.001,change.get_angle()),0.,1.)*weight
	socket.basis = Basis(Quaternion.IDENTITY.slerp(change,factor))*socket.basis
	skin.set_bone_global_pose(idx,socket)


func _shift(skin: Skeleton3D, id: String, offset: Vector3) -> void:
	skin.set_bone_pose_position(joints[id],rest[id]+offset)


func _rotate(skin: Skeleton3D, id: String, radians: Vector3) -> void:
	var idx: int = joints[id]
	skin.set_bone_pose_rotation(idx,Quaternion.from_euler(radians)*skin.get_bone_pose_rotation(idx))
