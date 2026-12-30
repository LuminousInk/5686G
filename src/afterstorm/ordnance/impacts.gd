extends MultiMeshInstance3D

# Small fragments and brass never affect health or collision. Sweep each
# moving piece against the real scene. Park cold pieces in the same batch.
const LIMIT := 118
const LIFE := 38.
const WATER := Color("a9bfcd")
const UP := Vector3.UP
const GRAVITY := Vector3(0,-9.81,0)
const TINT := {
	"stone":Color("b3a798"), "dirt":Color("805a3d"),
	"wood":Color("b5834f"), "metal":Color("77716b")}
const SCALE := {
	"stone":Vector3(.031,.022,.027), "dirt":Vector3(.014,.015,.022),
	"wood":Vector3(.009,.054,.011), "metal":Vector3(.006,.018,.009)}
var host
var pool
var rng := RandomNumberGenerator.new()
var axis := PackedVector3Array()
var speed := PackedVector3Array()
var transforms: Array[Transform3D] = []
var travel := PackedFloat32Array()
var bounce := PackedFloat32Array()
var size := PackedVector3Array()
var sleep := PackedByteArray()
var color := PackedColorArray()
var active := 0
var cursor := 0
var strikes := 0
var caroms := 0
var sprays := 0
var landings := 0
var last_contact := ""
var clock := 0.
var cull_at := 0.


func setup(station) -> void:
	name = "ChipScatter"
	host = station
	pool = host.game.armory.vfx
	pool.reactions = self
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = sliver()
	batch.instance_count = LIMIT
	batch.visible_instance_count = 0
	multimesh = batch
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	for list in [axis,speed,transforms,travel,bounce,size,sleep,color]:
		list.resize(LIMIT)
	clear()


func clear() -> void:
	rng.seed = 31788
	active = 0
	cursor = 0
	clock = 0.
	cull_at = 0.
	multimesh.visible_instance_count = 0
	hide()


func sliver() -> ArrayMesh:
	var points := [
		Vector3(-.48,-.32,-.5),Vector3(.48,-.46,-.12),Vector3(-.29,-.39,.45),
		Vector3(-.23,.32,-.24),Vector3(.32,.49,-.19),Vector3(-.12,.45,.31)]
	var build := SurfaceTool.new()
	build.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in [0,1,2, 3,5,4, 0,4,1, 0,3,4, 1,4,5, 1,5,2, 2,5,3, 0,2,3]:
		build.add_vertex(points[j])
	build.generate_normals()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = .79
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	build.set_material(paint)
	return build.commit()


func puddle(at: Vector3) -> bool:
	return at.y<-.108 and at.y>-.35 and Vector2(at.x,at.z).length_squared()<44.4


func moisture(at: Vector3) -> float:
	return 1. if puddle(at) else host.moisture_at(at)


func emit_at(at: Vector3, push: Vector3, piece: Vector3, tint: Color, wet: bool) -> void:
	var slot := active
	if active==LIMIT:
		slot = cursor
		cursor = (cursor+1)%LIMIT
	else:
		active += 1
	speed[slot] = push
	var spin := Vector3(rng.randfn(),rng.randfn(),rng.randfn()).normalized()
	axis[slot] = spin*rng.randf_range(4.,21.)
	size[slot] = piece*rng.randf_range(.45,1.27)
	color[slot] = tint.lerp(Color("191a17"),rng.randf_range(.0,.31))
	var basis := Basis(spin,rng.randf()*TAU)
	transforms[slot] = Transform3D(basis,at+push*.003)
	travel[slot] = clock+(rng.randf_range(.19,.41) if wet else LIFE)
	bounce[slot] = 0. if wet else rng.randf_range(.18,.42)
	sleep[slot] = 0
	draw_fragment(slot)
	multimesh.set_instance_color(slot,color[slot])
	show()


func draw_fragment(slot: int) -> void:
	var f := transforms[slot]
	f.basis = f.basis.scaled_local(size[slot])
	multimesh.set_instance_transform(slot,f)


# Only near impacts need individual paths. The existing pooled particles
# are still available for far fights, blood, ichor and unhosted scenes.
func scatter(kind: String, at: Vector3, normal: Vector3, cloud: CPUParticles3D, body: Object) -> bool:
	if not kind in TINT or at.distance_squared_to(host.game.player.position)>42.*42.:
		return false
	strikes += 1
	var n := normal.normalized() if not normal.is_zero_approx() else UP
	var wet := moisture(at)
	var spray := wet>.36 and n.y>.36
	var count := 3 if kind=="metal" else 11
	if spray:
		sprays += 1
		count += 9
	var metal := kind=="metal"
	var breaker: bool = body!=null and body.has_meta("afterstorm_circuit") and host.grid.engaged
	if (metal or kind=="stone") and not breaker:
		host.copper.filings(at+n*.021,n,18 if metal else 3,6.43 if metal else 4.6,.45)
	cloud.gravity = Vector3.UP*.71+host.wind*(.19+.21*wet)
	cloud.spread = 48 if spray else 33
	cloud.color = cloud.color.lerp(Color(.75,.81,.86,.27),wet*(.97 if metal else .72))
	cloud.initial_velocity_max *= 1.17 if spray else 1.
	var level := .52 if GameSettings.value("quality")<.5 else 1.
	for j in roundi(level*count):
		var mist := spray and (puddle(at) or j%2==0)
		var v := Vector3(rng.randfn(),rng.randfn(),rng.randfn())*.58
		v += n*(1.45 if mist else .55)
		if v.dot(n)<0.:
			v = v.bounce(n)
		var k := Vector3(.008,.022,.008) if mist else Vector3(SCALE[kind])
		var hue := WATER if mist else Color(TINT[kind])
		var force := rng.randf_range(1.,6.) if mist else rng.randf_range(.97,4.18)
		emit_at(at+n*.012,v.normalized()*force,k,hue,mist)
	multimesh.visible_instance_count = active
	return true


func expire(slot: int) -> void:
	active -= 1
	if slot<active:
		transforms[slot] = transforms[active]
		for list in [axis,speed,travel,bounce,size,color,sleep]:
			list[slot] = list[active]
		multimesh.set_instance_color(slot,color[slot])
		draw_fragment(slot)


func tick(dt: float) -> void:
	var player: Vector3 = host.game.player.position
	for item in pool.cases:
		if item.left>0.:
			tumble(item,dt,player)
	if active==0:
		return
	clock += dt
	var nearby := clock>=cull_at
	if nearby:
		cull_at = clock+.62
	var slot := 0
	while slot<active:
		var from := transforms[slot].origin
		if travel[slot]<=clock or (nearby and from.distance_squared_to(player)>50.*50.):
			expire(slot)
			continue
		if sleep[slot]==0:
			fly(slot,dt,from)
		slot += 1
	visible = active>0
	multimesh.visible_instance_count = active


func fly(slot: int, dt: float, from: Vector3) -> void:
	var v := speed[slot]
	var relative: Vector3 = v-host.wind*.38
	v += (GRAVITY-relative*minf(2.,.046*relative.length()))*dt
	var position_to := from+v*dt
	var hit: Dictionary = host.sound.room.hit(from,position_to)
	if hit:
		caroms += 1
		var n: Vector3 = hit.normal
		position_to = hit.position+n*(.41*size[slot][size[slot].min_axis_index()])
		v = v.bounce(n)*bounce[slot]
		axis[slot] *= .54
		if bounce[slot]<=0. or puddle(hit.position):
			travel[slot] = clock
			if puddle(hit.position):
				host.tracks.wave(hit.position,.24)
		elif v.length_squared()<.48 and n.y>.5:
			sleep[slot] = 1
			landings += 1
	speed[slot] = v
	var w := axis[slot]
	transforms[slot] = Transform3D(transforms[slot].basis.rotated(w.normalized(),w.length()*dt),position_to)
	draw_fragment(slot)


func tumble(item: Dictionary, dt: float, player: Vector3) -> void:
	var node: Node3D = item.node
	var start := node.global_position
	item.left -= dt
	if item.left<=0. or player.distance_squared_to(start)>60.*60.:
		node.hide()
		item.left = 0.
		return
	if item.rest:
		return
	var v: Vector3 = item.way+GRAVITY*dt
	var end := start+v*dt
	var hit: Dictionary = host.sound.room.hit(start,end)
	node.rotation += item.spin*dt
	if hit:
		var surface := Feel.surface(hit.collider)
		var n: Vector3 = hit.normal
		var loose := surface in ["dirt","wood"]
		var wet := moisture(hit.position)
		end = hit.position+n*.006
		var incoming := absf(n.dot(v))
		var friction := lerpf(.53 if loose else .73,.42,wet)
		v = v.slide(n)*friction+n*incoming*(.19 if loose else .36)*(1.-.52*wet)
		item.spin *= .43
		if not item.rang and incoming>.32:
			item.rang = true
			last_contact = surface
			if wet>.26 and n.y>.51:
				host.tracks.wave(end,.31*wet)
			pool.arrived.emit("brass",end)
		if n.y>.38 and absf(v.dot(n))<.3 and v.length_squared()<.76:
			item.rest = true
			var axis_y := node.global_basis.y.slide(n).normalized()
			if axis_y.length_squared()<.8:
				axis_y = Vector3.RIGHT.slide(n).normalized()
			node.global_basis = Basis(axis_y.cross(n),axis_y,n)
	node.global_position = end
	item.way = v
