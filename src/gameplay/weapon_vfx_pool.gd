class_name WeaponVfxPool
extends Node3D

# Every shot effect, built once and reused: rounds in flight, muzzle flash, smoke, impacts, holes and brass.
# Hits are resolved before any of this runs. Only the picture waits for the round to arrive.
signal arrived(kind: String, at: Vector3)
signal passed(from: Vector3, to: Vector3)
const ROUNDS := 16
const HOLES := 96
# Seconds a mark stays whole, then how long it takes to weather away.
const STAY := 100.0
const WEATHER := 20.0
const BURSTS := 6
const CASES := 28
const CASE_LIFE := 26.0
const FLASH := .04
const LOOK := {
	"metal":{"sparks":14,"chips":0,"dust":Color(.5,.48,.45,.22),"grain":Color("6d6258"),"hole":Color(.09,.085,.08,.95),"wide":.075},
	"stone":{"sparks":3,"chips":12,"dust":Color(.78,.74,.66,.5),"grain":Color("aca392"),"hole":Color(.2,.185,.165,.95),"wide":.12},
	"brick":{"sparks":2,"chips":14,"dust":Color(.66,.42,.32,.55),"grain":Color("8c5341"),"hole":Color(.3,.14,.1,.95),"wide":.13},
	"tin":{"sparks":9,"chips":0,"dust":Color(.52,.44,.38,.2),"grain":Color("6d6258"),"hole":Color(.05,.045,.04,.97),"wide":.06},
	"dirt":{"sparks":0,"chips":14,"dust":Color(.68,.52,.35,.62),"grain":Color("8a6a45"),"hole":Color(.2,.14,.09,.8),"wide":.15},
	"glass":{"sparks":0,"chips":14,"dust":Color(.7,.75,.7,.12),"grain":Color("5d7355"),"hole":Color.TRANSPARENT,"wide":0,"grit":Vector3(.018,.003,.03)},
	"wood":{"sparks":0,"chips":12,"dust":Color(.62,.5,.36,.34),"grain":Color("8d6a42"),"grit":Vector3(.008,.006,.075),"hole":Color(.11,.07,.04,.95),"wide":.085},
	"blood":{"sparks":0,"chips":5,"dust":Color(.42,.03,.02,.72),"grain":Color("5a0a06"),"hole":Color.TRANSPARENT,"wide":0},
	"ichor":{"sparks":0,"chips":5,"dust":Color(.24,.36,.05,.72),"grain":Color("3c5a10"),"hole":Color.TRANSPARENT,"wide":0}}
var rounds := []
var bursts := []
var cases := []
var smokes := []
var flash := OmniLight3D.new()
var flare := MeshInstance3D.new()
var follow: Node3D
var flash_left := 0.0
var glint := OmniLight3D.new()
var glint_left := 0.0
var holes := VfxParts.holes(HOLES)
var scars: Array[Dictionary] = []
var clock := 0.0
var sweep := 0
var brass := VfxParts.brass(CASES)
var next := {"round":0,"burst":0,"case":0,"smoke":0,"hole":0}


func _init() -> void:
	name = "WeaponVfx"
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
	glint.light_color = Color("ffc27a")
	glint.omni_range = 3.2
	glint.light_energy = 0
	glint.light_bake_mode = Light3D.BAKE_DISABLED
	add_child(glint)
	var glare := QuadMesh.new()
	glare.size = Vector2.ONE*.3
	var burn := ShaderMaterial.new()
	burn.shader = preload("res://gameplay/muzzle.gdshader")
	glare.material = burn
	flare.mesh = glare
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flare.hide()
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
	add_child(brass)
	for i in HOLES:
		scars.append({"born":-1.0,"tone":Color.TRANSPARENT,"left":1.0})
	for i in CASES:
		cases.append({"slot":i,"at":Vector3.ZERO,"turn":Vector3.ZERO,"way":Vector3.ZERO,"spin":Vector3.ZERO,"floor":0.0,"left":0.0,"rang":true,"still":true})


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
	passed.emit(from,to)
	# Flesh answers at once. Walls wait for the round.
	if kind in ["blood","ichor"]:
		burst(kind,to,normal)
		arrived.emit(kind,to)
		shot.kind = ""


func muzzle(tip: Node3D, at: Vector3, tint: Color, size := 1.0) -> void:
	follow = tip
	var reduced := VfxParts.reduced_motion()
	flash_left = 0 if reduced else FLASH
	flash.global_position = at
	flash.light_color = tint.lerp(Color("ffb364"),.75)
	flash.light_energy = 0 if reduced else 3.2*size
	flare.global_position = at
	flare.mesh.material.set_shader_parameter("tint",tint.lerp(Color("ff9a3c"),.6))
	flare.mesh.material.set_shader_parameter("spin",randf()*TAU)
	flare.scale = Vector3.ONE*randf_range(.75,1.25)*size
	flare.visible = not reduced
	var cloud: CPUParticles3D = smokes[take("smoke",smokes.size())]
	cloud.one_shot = true
	cloud.explosiveness = .8
	cloud.color = Color(.62,.59,.55,.2)
	cloud.initial_velocity_min = .4
	cloud.initial_velocity_max = 1.5
	cloud.direction = -tip.global_basis.z.normalized() if tip.is_inside_tree() else Vector3.UP
	cloud.global_position = at
	cloud.show()
	cloud.restart()


func burst(kind: String, at: Vector3, normal: Vector3) -> void:
	if not LOOK.has(kind):
		return
	var look: Dictionary = LOOK[kind]
	var group: Array = bursts[take("burst",BURSTS)]
	var reduced := VfxParts.reduced_motion()
	if reduced:
		glint.light_energy = 0
		glint_left = 0
	# A recycled slot can still be shedding fragments from its last surface.
	group[0].visible = not reduced and look.sparks>0
	group[1].visible = not reduced and look.chips>0
	group[2].show()
	for i in 3:
		if not group[i].visible:
			group[i].emitting = false
			continue
		group[i].global_position = at+normal*.03
		group[i].direction = normal
	group[1].color = look.grain
	group[2].color = look.dust
	group[2].amount = 3 if reduced else 7
	group[2].initial_velocity_min = .15 if reduced else .5
	group[2].initial_velocity_max = .55 if reduced else (2.6 if kind=="dirt" else 1.7)
	if group[0].visible:
		group[0].amount = look.sparks
		group[0].restart()
		if look.sparks>4:
			glint.global_position = at+normal*.15
			glint.light_energy = 1.1
			glint_left = .05
	if group[1].visible:
		group[1].amount = look.chips
		group[1].mesh.size = look.get("grit",Vector3(.022,.016,.026))
		group[1].restart()
	group[2].restart()


func hole(kind: String, at: Vector3, normal: Vector3) -> void:
	var look: Dictionary = LOOK[kind]
	var up := Vector3.RIGHT if absf(normal.y)>.98 else Vector3.UP
	var face := Basis.looking_at(-normal,up).rotated(normal,randf()*TAU).scaled(Vector3.ONE*look.wide*randf_range(.8,1.2))
	var index := take("hole",HOLES)
	holes.multimesh.set_instance_transform(index,Transform3D(face,at+normal*.006))
	holes.multimesh.set_instance_color(index,look.hole)
	scars[index].born = clock
	scars[index].tone = look.hole
	scars[index].left = 1.0
	holes.multimesh.visible_instance_count = maxi(holes.multimesh.visible_instance_count,index+1)


func eject(at: Vector3, way: Vector3, ground: float) -> void:
	var item: Dictionary = cases[take("case",CASES)]
	item.merge({"at":at,"turn":Vector3(randf()*TAU,randf()*TAU,0),"way":way,"spin":Vector3(randf_range(9,24),randf_range(-14,14),randf_range(-9,9)),
		"floor":ground,"left":CASE_LIFE,"rang":false,"still":false},true)
	lay(item)


func lay(item: Dictionary) -> void:
	brass.multimesh.set_instance_transform(item.slot,Transform3D(Basis.from_euler(item.turn),item.at))


func clear() -> void:
	holes.multimesh.visible_instance_count = 0
	next.hole = 0
	flash_left = 0
	glint_left = 0
	flash.light_energy = 0
	glint.light_energy = 0
	flare.hide()
	for group in bursts+[smokes]:
		for effect in group:
			effect.emitting = false
			effect.hide()
	for shot in rounds:
		shot.live = false
		shot.node.hide()
	for item in cases:
		item.left = 0
		brass.multimesh.set_instance_transform(item.slot,VfxParts.GONE)


# One mark a frame grows older, so the cost never changes however many there are.
func weather() -> void:
	sweep = (sweep+1)%HOLES
	var scar := scars[sweep]
	if sweep>=holes.multimesh.visible_instance_count or scar.born<0 or clock-scar.born<STAY:
		return
	var tone: Color = scar.tone
	scar.left = 1-clampf((clock-scar.born-STAY)/WEATHER,0,1)
	tone.a *= scar.left
	holes.multimesh.set_instance_color(sweep,tone)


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
	clock += delta
	weather()
	glint_left -= delta
	if glint_left<=0:
		glint.light_energy = 0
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
	flash_left = maxf(0,flash_left-delta)
	if flash_left==0:
		flash.light_energy = 0
		flare.hide()
	for item in cases:
		if item.left<=0:
			continue
		tumble(item,delta)


func tumble(item: Dictionary, delta: float) -> void:
	item.left -= delta
	if item.left<=0:
		brass.multimesh.set_instance_transform(item.slot,VfxParts.GONE)
		return
	if item.still:
		return
	item.way.y -= 9.8*delta
	item.at += item.way*delta
	item.turn += item.spin*delta
	if item.at.y<item.floor+.006 and item.way.y<0:
		item.at.y = item.floor+.006
		item.way = Vector3(item.way.x*.5+randf_range(-.15,.15),-item.way.y*.38,item.way.z*.5+randf_range(-.15,.15))
		item.spin *= .55
		if absf(item.way.y)<.25:
			item.still = true
			item.turn = Vector3(PI/2,item.turn.y,0)
		if not item.rang:
			item.rang = true
			arrived.emit("brass",item.at)
	lay(item)
