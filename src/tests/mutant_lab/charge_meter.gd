extends RefCounted
## A fictional readout on the hand guard. Only the separate accessory turns.
## The game's ammo state drives the display in one direction.

const Props = preload("res://tests/mutant_lab/prop_source.gd")
const Light = preload("res://tests/mutant_lab/charge_meter.gdshader")
const PARTS := ["Housing", "Rotor", "Indicator"]
const STEP := TAU / 3.0

var root: Node3D
var rotor: MeshInstance3D
var indicator: MeshInstance3D
var housing: MeshInstance3D
var material: ShaderMaterial
var angle := 0.0
var reading := 1.0
var warning := 0.0


func attach(parent: Node3D, stock: Props, entry: Dictionary) -> bool:
	if root or not parent or not stock:
		return false
	root = stock.instance(entry)
	if not root:
		return false
	parent.add_child(root)
	var pieces := {}
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var label := String(part.name)
		if label not in PARTS or pieces.has(label) or part.mesh.get_surface_count() != 1 or \
				not part.transform.is_equal_approx(Transform3D.IDENTITY):
			return false
		pieces[label] = part
	if not pieces.has_all(PARTS):
		return false
	rotor = pieces.Rotor
	housing = pieces.Housing
	indicator = pieces.Indicator
	if not (indicator.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV):
		return false
	material = ShaderMaterial.new()
	material.shader = Light
	indicator.material_override = material
	indicator.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return true


func intact() -> bool:
	for part in [rotor, housing, indicator]:
		if not is_instance_valid(part) or not part.visible or not root.is_ancestor_of(part):
			return false
	return root.visible and indicator.material_override == material


static func turn(phase: float) -> float:
	# Two catches coincide with the two weight transfers in the motion.
	var a := smoothstep(0.245, 0.37, phase)
	var b := smoothstep(0.475, 0.605, phase)
	var settle := smoothstep(0.605, 0.66, phase)
	return a * 0.46 + b * 0.57 - settle * 0.03


func show_level(remaining: int, capacity: int, cycles: int, progress: float, color: Color) -> void:
	angle = STEP * (cycles % 3 + turn(progress))
	rotor.rotation.x = angle
	reading = float(remaining) / capacity
	material.set_shader_parameter("tint", color)
	material.set_shader_parameter("reserve", reading)
	material.set_shader_parameter("activity", sin(PI * progress))


func set_warning(value: float) -> void:
	if warning != value:
		warning = value
		material.set_shader_parameter("warning", value)


func cancel(start: float, end: float, progress: float) -> void:
	# A terminal interruption returns the dial to the last completed catch.
	# Leave the visible reserve at the actual number of rounds.
	angle = lerpf(start, end, smoothstep(0.0, 1.0, progress))
	rotor.rotation.x = angle
	set_warning(0.0)
	material.set_shader_parameter("activity", 0.0)
