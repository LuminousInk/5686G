extends Node3D

# Each return stroke is one finite pulse. A visible leader, direct flash and
# propagating acoustic wave follow the same three-dimensional channel.
signal struck(point: Vector3)
const Channel := preload("channel.gdshader")
const SPEED := 343.
const COLOR := Color("c9defd")
var game
var host
var bank: SoundBank
var arc := MeshInstance3D.new()
var field := OmniLight3D.new()
var base := OmniLight3D.new()
var finish := ShaderMaterial.new()
var stream := RandomNumberGenerator.new()
var queue: Array[Dictionary] = []
var leader_id := -1
var strikes := 0
var heard := 0
var timer := 4.
var power := 0.
var distance := 0.
var origin: Vector3
var impact: Vector3
var arrive := 0.
var expected := 0.
var roll := 0.
var age := 4.


func setup(scene) -> void:
	host = scene
	game = host.game
	name = "LineDischarge"
	bank = game.score.bank
	arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arc.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	arc.extra_cull_margin = 6.
	finish.shader = Channel
	finish.render_priority = -4
	arc.material_override = finish
	arc.hide()
	add_child(arc)
	for lamp in [field,base]:
		lamp.light_color = COLOR
		lamp.light_specular = 1.2
		lamp.light_energy = 0.
		lamp.light_indirect_energy = 0.
		lamp.light_bake_mode = Light3D.BAKE_DISABLED
		lamp.light_volumetric_fog_energy = .44
		lamp.light_cull_mask = 1 | Visuals.BOUNCED
		lamp.hide()
		add_child(lamp)
	field.omni_range = 131.
	field.omni_attenuation = .19
	base.omni_range = 25.
	base.omni_attenuation = .36


func reset() -> void:
	leader_id = -1
	arc.hide()
	base.hide()
	field.hide()
	queue.clear()
	timer = 4.
	age = 4.
	roll = 0.
	host.flash = 0.


# A faint stepped leader precedes the return channel. It must not fire
# the breaker or start a sound wave. Reuse the exact branch geometry.
func lead(start: Vector3,end: Vector3,seed_id: int,until: float) -> void:
	if GameSettings.value("lightning")<.5:
		return
	if leader_id!=seed_id:
		channel(start,end,seed_id)
		leader_id = seed_id
	var fraction := clampf(1.-until/.104,0.,1.)
	finish.set_shader_parameter("progress",.13+.84*sqrt(fraction))
	finish.set_shader_parameter("current",lerpf(.045,.22,fraction))
	finish.set_shader_parameter("opacity",host.front)
	arc.show()


func strike(start: Vector3, end: Vector3, strength: float, seed_id: int) -> void:
	strikes += 1
	origin = start
	impact = end
	struck.emit(impact)
	power = strength
	host.skyline.flash_origin = end.lerp(start,.49)
	field.position = end.lerp(start,.22)
	base.position = end+Vector3.UP*2.
	timer = 0.
	age = 0.
	var ear: Vector3 = host.sound.room.ear
	distance = end.distance_to(ear)
	expected = distance/SPEED
	arrive = -1.
	# Diffuse energy comes down from higher parts of the same channel.
	queue.append({"at":end,"age":0.,"direct":true,"strength":strength})
	queue.append({"at":start.lerp(end,.37),"age":-.21,"direct":false,"strength":strength})
	var ready := leader_id==seed_id
	leader_id = -1
	if GameSettings.value("lightning")<.5:
		arc.hide()
		return
	if not ready:
		channel(start,end,seed_id)
	arc.show()


func channel(start: Vector3,end: Vector3,seed_id: int) -> void:
	stream.seed = seed_id*13+39177
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points := branch(start,end,7,.131)
	ribbon(tool,points,1.,1.,0.,1.)
	for i in 9:
		var fraction := stream.randf_range(.08,.85)
		var root := points[roundi(fraction*(points.size()-1))]
		var size := (1.-fraction*.6)*stream.randf_range(.11,.37)*start.distance_to(end)
		var turn := stream.randf_range(-PI,PI)
		var target := root+Vector3(cos(turn),-stream.randf_range(.23,.95),sin(turn))*size
		target.y = maxf(target.y,5.)
		var fork := branch(root,target,5,.137)
		ribbon(tool,fork,.46,.45,fraction,.36)
		for j in 2:
			var stem := fork[stream.randi_range(9,21)]
			var tip := stem+Vector3(stream.randf_range(-.58,.58),-.31,stream.randf_range(-.58,.58))*size
			tip.y = maxf(4.,tip.y)
			ribbon(tool,branch(stem,tip,3,.19),.21,.28,fraction+.1,.26)
	arc.mesh = tool.commit()


func branch(a: Vector3, b: Vector3, count: int, jag: float) -> PackedVector3Array:
	var points := PackedVector3Array([a,b])
	for i in count:
		var next := PackedVector3Array()
		for j in points.size()-1:
			var p := points[j]
			var q := points[j+1]
			var radius := p.distance_to(q)*jag
			var shift := Vector3(stream.randfn(),stream.randfn()*.32,stream.randfn())
			shift = shift.slide(p.direction_to(q)).limit_length(1.52)
			var mid := (p+q)*.5+shift*radius
			mid.y = maxf(minf(a.y,b.y),mid.y)
			next.append(p)
			next.append(mid)
		next.append(b)
		points = next
	return points


func ribbon(tool: SurfaceTool, path: PackedVector3Array, energy: float, width: float, start: float, span: float) -> void:
	var last := path.size()-1
	for i in last:
		var span_m := path[i].distance_to(path[i+1])
		if span_m<.00001:
			continue
		var tangent := path[i].direction_to(path[i+1])
		for k in [0,1,2,2,1,3]:
			var point: int = i+(k>>1)
			var u := float(point)/last
			var fade := 1.-(smoothstep(.15,1.,u)*.93 if width<1. else 0.)
			tool.set_normal(tangent)
			tool.set_uv2(Vector2(span_m,float(point-i)))
			tool.set_uv(Vector2(1 if k%2 else -1,minf(1.,start+span*u)))
			tool.set_color(Color(energy*fade,width,0.))
			tool.add_vertex(path[point])


func tick(delta: float) -> void:
	age += delta
	timer += delta
	if timer<=.9 and GameSettings.value("lightning")>=.5:
		# A single bright crest and a cooling tail, without repeating full-screen flashes.
		var peak := smoothstep(.018,.043,timer)*exp(-12.*maxf(0.,timer-.045))
		var after := .16*exp(-5.8*timer)
		var leader := smoothstep(.0,.029,timer)
		var amount := power*(peak+after)
		host.flash = minf(1.,amount*.84)
		finish.set_shader_parameter("progress",.94+.06*leader)
		finish.set_shader_parameter("current",amount)
		finish.set_shader_parameter("opacity",host.front)
		field.visible = amount>.016
		base.visible = amount>.025 and distance<90.
		field.light_energy = amount*4.7
		base.light_energy = amount*13.
		arc.visible = timer<.52
	else:
		host.flash = 0.
		if arc.visible and (leader_id<0 or GameSettings.value("lightning")<.5):
			arc.hide()
		base.hide()
		field.hide()
	for i in range(queue.size()-1,-1,-1):
		var wave := queue[i]
		wave.age += delta
		var ear: Vector3 = host.sound.room.ear
		var gap: float = ear.distance_to(wave.at)
		if wave.age*SPEED>=gap:
			rumble(ear,wave,gap)
			queue.remove_at(i)


func rumble(ear: Vector3, wave: Dictionary, gap: float) -> void:
	var gain := clampf(4.-linear_to_db(maxf(1.,gap/37.)),-10.,4.)
	var direct: bool = wave.direct
	var source: Vector3 = wave.at
	if direct:
		heard += 1
		arrive = wave.age
		var amount := clampf(1.-gap/133.,0.,1.)*float(wave.strength)
		game.shake.add(.23*amount)
		# The emitters have a finite mix radius. Preserve bearing, distance
		# attenuation and travel time even for a stroke a kilometre away.
		var point := ear+ear.direction_to(source)*7.5
		var name_id := "thunder.near" if gap<104. else "thunder.far"
		if gap<65.:
			var edge := 1.-smoothstep(21.,65.,gap)
			bank.at("thunder.crack",point,-11.+edge*15.,stream.randf_range(.9,1.05))
			gain -= edge*2.
		bank.at(name_id,point,gain+1.6+2.3*smoothstep(128.,155.,gap),stream.randf_range(.86,1.02))
	else:
		bank.play("thunder.far",gain+2.1-host.sound.room.shelter*7.,stream.randf_range(.67,.94))
