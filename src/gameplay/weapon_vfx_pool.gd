class_name WeaponVfxPool
extends Node3D

# Every shot effect, built once and reused: rounds in flight, muzzle flash, smoke, impacts, holes and brass.
# Hits are resolved before any of this runs. Only the picture waits for the round to arrive.
signal arrived(kind: String, at: Vector3)
const ROUNDS := 16
const HOLES := 64
const BURSTS := 6
const CASES := 10
const FLASH := .061
const LOOK := {
	"metal":{"sparks":14,"chips":0,"dust":Color(.5,.48,.45,.22),"grain":Color("6d6258"),"hole":Color(.09,.085,.08,.95),"wide":.075},
	"stone":{"sparks":3,"chips":12,"dust":Color(.78,.74,.66,.5),"grain":Color("aca392"),"hole":Color(.2,.185,.165,.95),"wide":.12},
	"dirt":{"sparks":0,"chips":14,"dust":Color(.68,.52,.35,.62),"grain":Color("8a6a45"),"hole":Color(.2,.14,.09,.8),"wide":.15},
	"wood":{"sparks":0,"chips":12,"dust":Color(.62,.5,.36,.34),"grain":Color("8d6a42"),"hole":Color(.11,.07,.04,.95),"wide":.085},
	"blood":{"sparks":0,"chips":5,"dust":Color(.42,.03,.02,.72),"grain":Color("5a0a06"),"hole":Color.TRANSPARENT,"wide":0},
	"ichor":{"sparks":0,"chips":5,"dust":Color(.24,.36,.05,.72),"grain":Color("3c5a10"),"hole":Color.TRANSPARENT,"wide":0}}
const MATERIAL := {"metal":0,"stone":1,"wood":2,"dirt":3}
var random := RandomNumberGenerator.new()
var age := 0.
var glow_until := 0.
var reactions
var rounds := []
var bursts := []
var cases := []
var smokes := []
var flash := OmniLight3D.new()
var flare := preload("res://afterstorm/ordnance/plume.gd").new()
var project: Callable
var first_frame := false
var lamp_power := 0.
var shoot_axis := Vector3.FORWARD
var follow: Node3D
var flash_left := 0.0
var holes := VfxParts.holes(HOLES)
var next := {"round":0,"burst":0,"case":0,"smoke":0,"hole":0}


func _init() -> void:
	name = "WeaponVfx"
	process_priority = 11
	random.seed = 8920
	for i in ROUNDS:
		var node := MeshInstance3D.new()
		var quad := QuadMesh.new()
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://gameplay/tracer.gdshader")
		quad.material = paint
		node.mesh = quad
		node.custom_aabb = AABB(Vector3.ONE*-30000,Vector3.ONE*60000)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.hide()
		add_child(node)
		rounds.append({"node":node,"paint":paint,"live":false})
	flash.light_color = Color("ffb364")
	flash.omni_range = 7
	flash.light_energy = 0
	flash.light_bake_mode = Light3D.BAKE_DISABLED
	add_child(flash)
	flash.light_size = .061
	add_child(flare)
	for i in 3:
		smokes.append(VfxParts.puff(self,5,.7,.05,.34))
	for i in BURSTS:
		var sparks := VfxParts.grit(self,16,Vector3(.006,.09,.006),true)
		var chips := VfxParts.grit(self,14,Vector3(.022,.016,.026),false)
		var dust := VfxParts.puff(self,7,.8,.09,.6)
		dust.explosiveness = .95
		dust.one_shot = true
		bursts.append([sparks,chips,dust])
	add_child(holes)
	for i in CASES:
		cases.append(VfxParts.brass(self))


func take(id: String, size: int) -> int:
	var index: int = next[id]
	next[id] = (index+1)%size
	return index


# A round leaves. `kind` is empty when it hits nothing.
func shoot(from: Vector3, to: Vector3, normal: Vector3, kind: String, mark: bool, tint: Color, speed: float) -> void:
	var way := from.direction_to(to)
	var far := from.distance_to(to)
	var shot: Dictionary = rounds[take("round",ROUNDS)]
	if shot.live:
		land(shot)
	shot.merge({"live":true,"from":from,"way":way,"far":far,"gone":0.0,"speed":clampf(speed,120,180),"normal":normal,"kind":kind,"mark":mark},true)
	shot.paint.set_shader_parameter("tint",tint)
	# Flesh answers at once. Walls wait for the round.
	if kind in ["blood","ichor"]:
		burst(kind,to,normal)
		arrived.emit(kind,to)
		shot.kind = ""


func muzzle(tip: Node3D, at: Vector3, tint: Color, size := 1., way := Vector3.ZERO, lens := Callable()) -> void:
	follow = tip
	flash_left = FLASH
	first_frame = true
	project = lens
	shoot_axis = way if way!=Vector3.ZERO else tip.global_basis.z.normalized()
	flash.global_position = at+shoot_axis*.08
	flash.light_color = tint.lerp(Color("ffbd77"),.63)
	lamp_power = 2.9*size
	flash.light_energy = lamp_power
	flare.ignite(flash.global_position,shoot_axis,tint,1.25*size,false)
	var cloud: CPUParticles3D = smokes[take("smoke",smokes.size())]
	cloud.one_shot = true
	cloud.explosiveness = .8
	cloud.color = Color(.62,.59,.55,.2)
	cloud.initial_velocity_min = .4
	cloud.initial_velocity_max = 1.5
	cloud.direction = shoot_axis
	cloud.global_position = at
	cloud.show()
	cloud.restart()


func burst(kind: String, at: Vector3, normal: Vector3, body: Object = null) -> void:
	if not LOOK.has(kind):
		return
	var look: Dictionary = LOOK[kind]
	var group: Array = bursts[take("burst",BURSTS)]
	for i in 3:
		group[i].show()
		group[i].global_position = at+normal*.03
		group[i].direction = normal
	group[1].color = look.grain
	group[2].color = look.dust
	group[2].initial_velocity_min = .5
	group[2].initial_velocity_max = 2.6 if kind=="dirt" else 1.7
	group[2].gravity = Vector3(.15,.25,.1)
	group[2].spread = 34
	var fresh: bool = reactions and reactions.scatter(kind,at,normal,group[2],body)
	if look.sparks and not fresh:
		group[0].amount = look.sparks
		group[0].restart()
	if look.chips and not fresh:
		group[1].restart()
	group[2].restart()


func hole(kind: String, at: Vector3, normal: Vector3, hot := false) -> void:
	if not MATERIAL.has(kind) or normal.length_squared()<.01:
		return
	var look: Dictionary = LOOK[kind]
	var up := Vector3.RIGHT if absf(normal.y)>.98 else Vector3.UP
	var turn := random.randf_range(-.24,.24) if kind=="wood" else random.randf()*TAU
	var size: float = look.wide*random.randf_range(1.06,1.54)
	var face := Basis.looking_at(-normal,up).rotated(normal,turn).scaled(Vector3.ONE*size)
	var index := take("hole",HOLES)
	var wet: float = reactions.moisture(at) if reactions else 0.
	var variation := random.randi_range(0,2)
	holes.multimesh.set_instance_transform(index,Transform3D(face,at+normal*.003))
	holes.multimesh.set_instance_color(index,Color(1. if hot else .03,0,0,1))
	holes.multimesh.set_instance_custom_data(index,Color(MATERIAL[kind],variation,wet,age))
	glow_until = age+.9
	holes.multimesh.visible_instance_count = maxi(holes.multimesh.visible_instance_count,index+1)


func eject(at: Vector3, way: Vector3, ground: float) -> void:
	var item: Dictionary = cases[take("case",CASES)]
	item.rest = false
	item.node.global_position = at
	item.node.rotation = Vector3(random.randf()*TAU,random.randf()*TAU,0)
	item.node.show()
	item.merge({"way":way,"spin":Vector3(random.randf_range(9,24),random.randf_range(-14,14),random.randf_range(-9,9)),"floor":ground,"left":44. if reactions else 2.4,"rang":false},true)


func clear() -> void:
	holes.multimesh.visible_instance_count = 0
	next.hole = 0
	flash_left = 0
	flash.light_energy = 0
	flare.hide()
	if reactions:
		reactions.clear()
	for pt in smokes:
		pt.emitting = false
		pt.hide()
	for burst_nodes in bursts:
		for pt in burst_nodes:
			pt.emitting = false
			pt.hide()
	for shot in rounds:
		shot.live = false
		shot.node.hide()
	for item in cases:
		item.left = 0
		item.node.hide()


func land(shot: Dictionary) -> void:
	shot.live = false
	shot.node.hide()
	if not shot.kind:
		return
	var at: Vector3 = shot.from+shot.way*shot.far
	burst(shot.kind,at,shot.normal)
	if shot.mark:
		hole(shot.kind,at,shot.normal)
	arrived.emit(shot.kind,at)


func _process(delta: float) -> void:
	age += delta
	if glow_until>0.:
		holes.multimesh.mesh.material.set_shader_parameter("elapsed",age)
		if age>glow_until:
			glow_until = 0.
	for shot in rounds:
		if not shot.live:
			continue
		if shot.gone>=shot.far:
			land(shot)
			continue
		# Show the round in the barrel frame first, then let it run.
		var streak := minf(6.5,shot.speed*.04)
		var head: float = minf(shot.far,shot.gone+streak*.75)
		shot.paint.set_shader_parameter("tail",shot.from+shot.way*maxf(0,head-streak))
		shot.paint.set_shader_parameter("head",shot.from+shot.way*head)
		shot.node.show()
		shot.gone += shot.speed*delta
	if flash_left>0.:
		flash_left = maxf(0,flash_left-(minf(delta,.008) if first_frame else delta))
		first_frame = false
		var fraction := flash_left/FLASH
		flash.light_energy = lamp_power*fraction*fraction
		flare.after(1.-fraction)
		if is_instance_valid(follow) and project.is_valid():
			var at: Vector3 = project.call(follow.global_position)
			flare.global_position = at+shoot_axis*.08
			flash.global_position = flare.global_position
	if reactions:
		return
	for item in cases:
		if item.left<=0:
			continue
		tumble(item,delta)


func tumble(item: Dictionary, delta: float) -> void:
	item.left -= delta
	if item.left<=0:
		item.node.hide()
		return
	item.way.y -= 9.8*delta
	item.node.global_position += item.way*delta
	item.node.rotation += item.spin*delta
	if item.node.global_position.y<item.floor+.006 and item.way.y<0:
		item.node.global_position.y = item.floor+.006
		item.way = Vector3(item.way.x*.45,-item.way.y*.34,item.way.z*.45)
		item.spin *= .4
		if absf(item.way.y)<.25:
			item.way = Vector3.ZERO
			item.spin = Vector3.ZERO
			item.node.rotation.x = PI/2
		if not item.rang:
			item.rang = true
			arrived.emit("brass",item.node.global_position)
