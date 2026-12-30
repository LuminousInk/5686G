extends RefCounted

const Fittings = preload("fittings.gd")
const IRON := Color("343437")
const SOOT := Color("241f20")
const BRASS := Color("ad895d")
const RUST := Color("85422b")
const TEAL := Color("283f4380")
const ENAMEL := Color("ead8ad80")
const LETTER := Color("f4e8cfa8")
const CHROME := Color("98948a")
const BLACK := Color("29282880")
const STRIPE := Color("da912480")
const GLASS := Color("44606b4a")
const UP := Vector3.UP

var truss := Fittings.new()
var trim := Fittings.new()
var lamps: Array[OmniLight3D] = []
var drops := PackedVector3Array()
var pitch: float
var front: float
var rear: float
var angles: Array
var previous := -1.


func build(host: Node3D, yard: Dictionary, plan: Dictionary) -> void:
	pitch = deg_to_rad(yard.pitch)
	front = yard.front
	rear = yard.rear
	angles = yard.angles
	var order := [2, 3, 1, 4, 0, 5, 6, 7, 8]
	drops.resize(order.size())
	for i in angles.size():
		var axis := outward(i)
		var x := axis.cross(UP)
		var frame := Basis(x, UP, -axis)
		facade(i, frame)
		flue(i, frame)
		clerestory(i, frame)
		manifold(i, frame)
		var slot := order.find(i)
		drops[slot] = drop_light(frame, slot)
		if i < angles.size() - 2 and i % 2 == 0:
			var a := outward(i, -.5) * (front - .35) + UP * 6.48
			var b := outward(i+2, -.5) * (front - .35) + UP * 6.48
			trim.cable(SOOT, a, b, .63 + .12 * sin(i), .036)
	title()
	ladder()
	preload("service.gd").build(truss, trim, plan)
	host.add_child(truss.finish("BrazosRoundhouse"))
	host.add_child(trim.finish("Fittings", false))
	for slot in drops.size():
		var lamp := OmniLight3D.new()
		lamp.name = "Pendant%d" % (slot + 1)
		lamp.position = drops[slot] - UP * .17
		lamp.light_color = Color("ffbf79")
		lamp.omni_range = 5.7
		lamp.omni_attenuation = 1.44
		lamp.light_specular = .69
		lamp.light_volumetric_fog_energy = .46
		lamp.light_indirect_energy = .0
		lamp.hide()
		lamps.append(lamp)
		host.add_child(lamp)


func update(day: float, wet: float, power: float) -> void:
	var state := Vector3(day, wet, power)
	for metal in [truss, trim]:
		metal.skin.set_shader_parameter("weather", state)
	if previous == power:
		return
	previous = power
	for i in lamps.size():
		var on := smoothstep(0., .39, power * lamps.size() - i)
		lamps[i].visible = on > .01
		lamps[i].light_energy = on * 10.


func outward(i: int, part := .0) -> Vector3:
	return Vector3.FORWARD.rotated(UP, -deg_to_rad(angles[i]) - pitch * part)


func facade(i: int, frame: Basis) -> void:
	var axis := -frame.z
	var sign_base := axis * (front * cos(.5 * pitch) - .257) + UP * 6.11
	truss.block(IRON, sign_base, Vector3(1.05, .98, .095), frame)
	trim.block(ENAMEL, sign_base - axis * .058, Vector3(.99, .933, .026), frame)
	trim.block(TEAL, sign_base - axis * .080, Vector3(.92, .86, .027), frame)
	trim.letters(LETTER, str(i + 1), sign_base - axis * .119, frame, .53, .69)
	for side: float in [-1., 1.]:
		var left := outward(i, side * .5) * front
		var tongue := left - axis * .27
		trim.block(RUST, tongue + UP * 3.03, Vector3(.085, 4.95, .075), frame)
		for h in [.9, 2.6, 4.55]:
			trim.block(CHROME, tongue + UP * h, Vector3(.12, .064, .10), frame)
		if side < 0. or i == angles.size() - 1:
			var bottom := tongue - axis * .092 + UP * 1.23
			truss.block(BLACK, bottom, Vector3(.44, 2.13, .061), frame)
			for j in 5:
				var p := bottom + UP * (j - 2.) * .369 - axis * .036
				trim.plate(STRIPE, p, frame.x * .216 + UP * .117, UP * .094)


func flue(i: int, frame: Basis) -> void:
	var palette := [IRON, RUST, SOOT, IRON]
	var bottom := -frame.z * (front + 1.86) + UP * 7.04
	var body: Color = palette[i % 4]
	var apex := bottom + UP * (2.28 + .20 * sin(i * 1.21))
	if i == 1 or i == 7:
		apex -= UP * 1.18
	truss.block(SOOT, bottom, Vector3(1.08, .4, 1.18), frame)
	truss.pipe(body, bottom, bottom + UP * .51, .52, .36, 12)
	truss.pipe(body, bottom + UP * .5, apex, .335, .305, 12)
	for point in [bottom + UP * .48, apex - UP * .21, apex]:
		trim.pipe(IRON, point, point + UP * .08, .373, .373, 12)
	if i != 7:
		for dir in [frame.x, -frame.x, frame.z, -frame.z]:
			trim.beam(SOOT, apex + dir * .29, apex + dir * .34 + UP * .28, .046)
		var cover := apex + UP * .24
		truss.pipe(IRON, cover, cover + UP * .24, .52, .015, 12)
		trim.pipe(CHROME, cover - UP * .046, cover, .52, .52, 12)
	if i in [2, 4, 5, 8]:
		for n: float in [-1.,1.]:
			trim.beam(IRON, apex - UP * .3, bottom + frame.x * (1.20 * n) - frame.z * .92, .040)


func clerestory(i: int, frame: Basis) -> void:
	var start := -frame.z * (rear * cos(.5 * pitch) - .03) + UP * 3.77
	var step := frame.x * (2. * rear * sin(.5 * pitch) / 9.)
	# Leave every broken light and several whole rows open.
	for pane in 9:
		for row in 2:
			var fraction := fposmod(sin(pane * 34.71 + row * 19.1 + i * 77.7) * 187., 1.)
			if fraction < .42:
				continue
			var spot := start + (pane - 4.) * step + UP * (.41 + row * .85)
			var color := GLASS.lightened(fraction * .13)
			trim.plate(color, spot, .473 * step, UP * .398)
	for n: float in [-1., 1.]:
		var sill := -frame.z * (front + 3.99) + frame.x * n * .98 + UP * 7.24
		var high := -frame.z * (front + 8.68) + frame.x * n * 1.16 + UP * 7.63
		trim.beam(IRON, sill, high, .091)
		for j in 5:
			var post := sill.lerp(high, j * .25)
			trim.beam(IRON, post, post + UP * .33, .066)
		trim.beam(RUST, sill + UP * .33, high + UP * .33, .103)


# Follow each rear masonry chord, with the compressed air main just below
# the sill and alternating takeoffs. Keep the gauge inside player clearance.
func manifold(i: int, frame: Basis) -> void:
	var r := rear * cos(.5 * pitch) - .285
	var a := -frame.z * r + UP * 3.03
	var span := r * tan(.5 * pitch)
	for y in [.0,.205]:
		var high: Vector3 = a + UP * y
		trim.pipe(RUST if y else SOOT, high - frame.x * span, high + frame.x * span, .047, .047, 7)
	for side: float in [-1.,1.]:
		var brace := a + frame.x * side * (span - .64)
		trim.block(IRON,brace + UP * .099 - frame.z * .037,Vector3(.093,.428,.167),frame)
		for y in [.0,.205]:
			var collar: Vector3 = brace + UP * y
			trim.pipe(CHROME,collar - frame.x * .075,collar + frame.x * .075,.064,.064,7)
	if i % 2 == 1:
		var bracket := a - frame.x * 1.94 - UP * .22
		trim.cable(SOOT,bracket,bracket + frame.x * 3.88,.21 + .21 * sin(i),.024)
		for j in 2:
			trim.block(IRON,bracket + frame.x * j * 3.88 + UP * .08,Vector3(.071,.25,.062),frame)
		return
	var tap := a + frame.x * (1.61 if i % 4 == 0 else -1.61)
	var outlet := tap - UP * 1.54
	trim.pipe(IRON,tap,outlet,.049,.049,7)
	for rise in [.025,.69,1.42]:
		trim.pipe(BRASS,outlet + UP * (rise-.024),outlet + UP * (rise+.024),.071,.071,7)
	trim.block(STRIPE, outlet + UP * .274 + frame.z * .073,Vector3(.234,.047,.064),frame)
	var dial := outlet + UP * .907 + frame.z * .114
	trim.pipe(SOOT,dial - frame.z * .138,dial,.145,.145,8)
	trim.plate(ENAMEL,dial + frame.z * .003,frame.x * .098,UP * .098)
	trim.beam(IRON,dial + frame.z * .009,dial + frame.z * .009 + UP * .073 + frame.x * (.07 * cos(i)),.016)


func drop_light(frame: Basis, slot: int) -> Vector3:
	var apex := -frame.z * (front - .75) + UP * 6.09
	var shade := apex - UP * (1.06 + .16 * sin(4.2 * slot))
	var socket := shade - UP * .14
	trim.beam(IRON, apex, apex - .48 * frame.z, .069)
	trim.beam(IRON, apex, shade, .046)
	trim.pipe(TEAL, shade, socket, .114, .34, 12)
	trim.pipe(ENAMEL, socket, socket - UP * .037, .344, .351, 12)
	var bulb := Color("ffd28d")
	bulb.a = (slot + 1) / 100.
	trim.pipe(bulb, socket, socket - UP * .146, .14, .079)
	trim.pipe(bulb, socket - UP * .146, socket - UP * .183, .080, .003)
	return socket - UP * .105


func title() -> void:
	var axis := outward(4)
	var frame := Basis(axis.cross(UP), UP, -axis)
	var base := axis * (front + .68) + UP * 7.01
	# Stand the enamel panels clear of the smoke cowls. A loose lower
	# fixing leaves the final O slightly out of line with the crossbars.
	for j in range(-3, 4):
		var foot := base + frame.x * (1.68 * j)
		truss.beam(SOOT, foot - UP * .19, foot + UP * 2.91, .102)
		truss.beam(IRON, foot + UP * 2.66, foot + axis * 1.83, .078)
	for y in [1.23, 2.87]:
		truss.block(RUST, base + UP * y, Vector3(10.40, .103, .11), frame)
	for j in 6:
		var p := base + frame.x * ((j - 2.5) * 1.68) + UP * 2.09
		var tilt := frame.rotated(axis, -.038 if j == 4 else .0)
		truss.block(IRON, p - axis * .126, Vector3(1.611, 2.146, .130), tilt)
		trim.plate(BRASS, p - axis * .196, tilt.x * .793, tilt.y * 1.063)
		trim.plate(TEAL, p - axis * .204, tilt.x * .751, tilt.y * 1.019)
		trim.letters(LETTER, "BRAZOS"[j], p - axis * .237, tilt, 1.305, 1.714)
		for side: float in [-1., 1.]:
			var stud := p + tilt.y * (.946 * side)
			trim.pipe(CHROME, stud - axis * .204, stud - axis * .237, .040, .024, 5)


func ladder() -> void:
	var axis := outward(0, -.5)
	var out := UP.cross(axis)
	var p := axis * (front + 2.1) + out * .54
	for j: float in [-1., 1.]:
		trim.beam(IRON, p + axis * (.28 * j) + UP * .55, p + axis * (.28 * j) + UP * 7.98, .058)
	for j in 24:
		var at := p + UP * (.65 + .305 * j)
		trim.beam(CHROME, at - axis * .29, at + axis * .29, .043)
