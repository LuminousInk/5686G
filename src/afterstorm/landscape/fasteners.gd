extends RefCounted

# First lengths of the route splines and radial sidings are straight.
# All chairs share one cast with two spikes. It sits on the actual ties.
const Fittings = preload("fittings.gd")
const IRON := Color("54483f")
const CLIP := Color("886852")
const BOLT := Color("a2998c")
const STRIPE := Color("bf7a2380")
const STEEL := Color("817c75ed")
const UP := Vector3.UP
var deck := Fittings.new()
var chair := Fittings.new()
var rails := PackedVector3Array()


func build(host: Node3D, zone: Node3D, yard: Dictionary) -> void:
	var bridge: Basis = zone.get_node("Rails").basis
	for a in yard.angles:
		rails.append(Vector3.FORWARD.rotated(UP, -deg_to_rad(a)))
	for route in yard.routes.values():
		var point := Vector3(route[0][0], 0., route[0][1])
		if absf(point.length() - 7.85) < .1:
			rails.append(point.normalized())
	var chairs: Array[Transform3D] = []
	for n in 31:
		var offset := n * .49 - 7.35
		chairs.append(Transform3D(bridge, bridge.x * offset + UP * .069))
	for axis in rails:
		var basis := Basis(axis, UP, axis.cross(UP))
		for n in 11:
			chairs.append(Transform3D(basis, axis * (8.1 + n * .64) + UP * .0725))
	for side: float in [-1., 1.]:
		var center := Vector3(0., .007, .57 * side)
		chair.block(IRON, center, Vector3(.185, .018, .276))
		for sign_x: float in [-1., 1.]:
			var foot := center + Vector3(.036 * sign_x, .008, .084 * sign_x)
			chair.pipe(CLIP, foot, foot + UP * .033, .026, .011, 5)
	# Crown web and worn yellow indexing bands, all below ankle height.
	for side: float in [-1., 1.]:
		deck.block(IRON, bridge * Vector3(0., .08, .57 * side), Vector3(15., .017, .146), bridge)
		deck.block(STEEL, bridge * Vector3(0., .129, .57 * side), Vector3(15., .023, .093), bridge)
		for i in 15:
			var shoe := bridge * Vector3(i - 7., .051, side * 1.59)
			deck.block(STRIPE, shoe, Vector3(.35, .023, .087), bridge)
			deck.pipe(BOLT, shoe, shoe + UP * .032, .031, .012, 6)
		# Bolted joints have a plate on each side of the web.
		for offset in [-4.83, .0, 4.83]:
			var plate := bridge * Vector3(offset, .111, .57 * side)
			deck.block(IRON, plate, Vector3(.43, .042, .111), bridge)
			for n in 4:
				var at := plate + bridge.x * (.109 * (n - 1.5))
				deck.pipe(BOLT, at - .061 * bridge.z, at + .061 * bridge.z, .017, .017, 5)
	rim()
	host.add_child(deck.finish("TurntableRail", false))
	var cast := MultiMesh.new()
	cast.transform_format = MultiMesh.TRANSFORM_3D
	cast.mesh = chair.triangles.commit()
	chair.triangles.clear()
	cast.instance_count = chairs.size()
	for i in chairs.size():
		cast.set_instance_transform(i, chairs[i])
	var hardware := MultiMeshInstance3D.new()
	hardware.name = "Chairs"
	hardware.multimesh = cast
	hardware.material_override = chair.skin
	hardware.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	hardware.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hardware.visibility_range_end = 39.
	host.add_child(hardware)


func rim() -> void:
	for i in 144:
		var axis := Vector3.FORWARD.rotated(UP, TAU * i / 144.)
		var tangent := axis.cross(UP)
		var frame := Basis(tangent, UP, -axis)
		var center := axis * 7.522 + UP * -.133
		deck.block(IRON, center, Vector3(.332, .046, .046), frame)
		deck.block(STEEL, center + UP * .032, Vector3(.327, .021, .078), frame)
		if i % 3 == 2:
			var p := axis * 7.906 + UP * .015
			deck.block(IRON, p, Vector3(.151, .019, .116), frame)
			deck.pipe(BOLT, p, p + UP * .033, .043, .032, 6)
