extends MultiMeshInstance3D

# The relay throws incandescent beads of copper. A single 3D batch follows
# their cooling, drag and ricochets against the actual collision bodies.
const LIMIT := 136
const GRAVITY := Vector3(0,-9.81,0)
const LAMP := preload("plaques.gd")
var host
var lamp: OmniLight3D
var seeds := RandomNumberGenerator.new()
var sparks: Array[Vector3] = []
var speeds: Array[Vector3] = []
var heat := PackedFloat32Array()
var life := PackedFloat32Array()
var seen := 0
var bursts := 0
var hits := 0
var afterglow := 0.
var factor := 0.
var steps := 0


func setup(station) -> void:
	host = station
	name = "Copper"
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.instance_count = LIMIT
	batch.visible_instance_count = 0
	batch.mesh = QuadMesh.new()
	multimesh = batch
	sparks.resize(LIMIT)
	speeds.resize(LIMIT)
	heat.resize(LIMIT)
	life.resize(LIMIT)
	var mat := ShaderMaterial.new()
	mat.shader = preload("cooling.gdshader")
	mat.render_priority = 1
	material_override = mat
	custom_aabb = AABB(Vector3(-23,-6,-41),Vector3(46,38,66))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	lamp = LAMP.lamp(self,Vector3.ZERO,3.1,Color("ffd7a5"))
	host.grid.contact.connect(local)
	host.weather.bolt.struck.connect(strike)
	host.game.story.fired.connect(reset)
	reset("restored")


func reset(id: String) -> void:
	if id!="restored":
		return
	seen = 0
	seeds.seed = 6556
	afterglow = 0.
	multimesh.visible_instance_count = 0
	lamp.hide()
	hide()


func local(point: Vector3) -> void:
	var n := Vector3(-signf(point.x)*.47,0.,.881).normalized()
	burst(point+n*.071,n,26,5.56,.72)
	afterglow = .8
	lamp.position = point+n*.23


func strike(point: Vector3) -> void:
	if point.distance_squared_to(host.grid.plant.TERMINAL)<.01:
		burst(point,Vector3.UP,98,10.3,1.61)
		burst(host.grid.circuit.AXIS+Vector3.BACK*.14,Vector3.DOWN,32,5.4,1.17)


func burst(point: Vector3, direction: Vector3, count: int, speed: float, duration: float) -> void:
	bursts += 1
	filings(point,direction,count,speed,duration)


func filings(point: Vector3, direction: Vector3, count: int, speed: float, duration: float) -> void:
	# A road encounter may be kilometres from the yard.
	var bound := AABB(point-Vector3.ONE*9.,Vector3.ONE*18.)
	custom_aabb = custom_aabb.merge(bound) if seen>0 else bound
	var scale := .58 if GameSettings.value("quality")<.5 else 1.
	var flash := GameSettings.value("lightning")>=.5
	factor = 1. if flash else .099
	for n in mini(roundi(count*scale),LIMIT-seen):
		var push := Vector3(seeds.randfn(),seeds.randfn(),seeds.randfn())
		push = (push+direction*.74).normalized()
		if point.y<3. and push.dot(direction)<0.:
			push = push.bounce(direction)
		var fraction := seeds.randf_range(.29,1.18)
		sparks[seen] = point+push*seeds.randf_range(.004,.031)
		speeds[seen] = push*speed*fraction
		heat[seen] = seeds.randf_range(.81,1.)
		life[seen] = 1./(duration*seeds.randf_range(.53,1.3))
		seen += 1
	show()


func tick(delta: float) -> void:
	if not visible:
		return
	afterglow = maxf(0.,afterglow-7.8*delta)
	lamp.visible = afterglow>.04 and factor>.1
	lamp.light_energy = 4.1*afterglow*afterglow
	# The metre-high cabinet and its door are both solid to an escaping bead.
	# Outer beads travel farther. The quadratic term caps their terminal speed.
	var wind: Vector3 = host.wind*.32
	var slot := 0
	for i in seen:
		var warm: float = heat[i]-delta*life[i]*(1.+.73*host.rain)
		if warm<=.03:
			continue
		var from := sparks[i]
		var v := speeds[i]
		var relative := v-wind
		v += (GRAVITY-relative*minf(7.,.093*relative.length()))*delta
		var dest := from+v*delta
		var ray: Dictionary = host.sound.room.hit(from,dest)
		if ray:
			v = .33*v.bounce(ray.normal)
			dest = ray.position+ray.normal*.008
			warm *= .67
			hits += 1
			if v.length_squared()<.38:
				continue
		sparks[slot] = dest
		speeds[slot] = v
		heat[slot] = warm
		life[slot] = life[i]
		multimesh.set_instance_transform(slot,Transform3D(Basis.IDENTITY,dest))
		multimesh.set_instance_custom_data(slot,Color(v.x,v.y,v.z,warm*factor))
		slot += 1
	seen = slot
	steps += 1
	multimesh.visible_instance_count = seen
	visible = seen>0 or lamp.visible
