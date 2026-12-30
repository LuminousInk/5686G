extends RefCounted

# Metric dimensions of the original tank wagon in assets/props/yard.py.
# Rounded heads fit inside the existing coupler envelope. Leave the running
# gear, original lightmap, optional archive and every collider in place.
const Fittings = preload("fittings.gd")
const X := Vector3.RIGHT
const UP := Vector3.UP
const Z := Vector3.BACK
const BARREL := Vector3(0.,2.14,0.)
const STEEL := Color("49413b")
const IRON := Color("262423")
const RED := Color("8d331e80")
const CAUTION := Color("d69a4380")
const SIDES := 24
var skin := ShaderMaterial.new()
var cars := 0


func build(host: Node3D, gear: ShaderMaterial, original: MeshInstance3D) -> void:
	if not original.visible or YardMoves.ready():
		return
	var mounts: Array[Transform3D] = []
	var marks := PackedColorArray()
	var serials := [0,0]
	for car in YardSet.CARS:
		if not car[0].begins_with("tankcar_"):
			continue
		var product := int(car[0] == "tankcar_soot")
		var turn := Basis(UP, -deg_to_rad(car[3]))
		mounts.append(Transform3D(turn, Vector3(car[1],0.,car[2])))
		marks.append(Color(product, fposmod(car[1] * .372, 1.), serials[product] / 5., 1.))
		serials[product] += 1
	cars = mounts.size()
	if not cars:
		return
	skin.shader = preload("tankers.gdshader")
	skin.set_shader_parameter("iron",preload("maps/rusty_metal_04_diff_1k.jpg"))
	skin.set_shader_parameter("surface",preload("maps/rusty_metal_04_nor_gl_1k.jpg"))
	skin.set_shader_parameter("wash",preload("res://world/materials/wash.png"))
	skin.set_shader_parameter("stencil",preload("stencil.gd").atlas())
	host.add_child(group("TankShells",barrels(),mounts,marks,skin))
	host.add_child(group("TankFittings",hardware(),mounts,PackedColorArray(),gear))


func group(id: String, mesh: Mesh, frames: Array[Transform3D], marks: PackedColorArray, paint: ShaderMaterial) -> MultiMeshInstance3D:
	var field := MultiMesh.new()
	field.transform_format = MultiMesh.TRANSFORM_3D
	field.use_custom_data = not marks.is_empty()
	field.mesh = mesh
	field.instance_count = frames.size()
	for i in frames.size():
		field.set_instance_transform(i,frames[i])
		if field.use_custom_data:
			field.set_instance_custom_data(i,marks[i])
	var node := MultiMeshInstance3D.new()
	node.name = id
	node.multimesh = field
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# The existing stock casts its full shadow, including the tank bands.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override = paint
	return node


func update(day: float, water: float, flash: Vector4) -> void:
	if cars:
		skin.set_shader_parameter("weather",Vector2(day,water))
		skin.set_shader_parameter("sky_pulse",flash)


static func barrels() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	# Each ring gives longitudinal position, radius and outward slope.
	var rings := [[0.,1.043,0.],[1.71,1.043,.0],[1.726,1.086,-.55],
		[1.854,1.086,.55],[1.87,1.043,0.],[2.884,1.043,0.]]
	for i in range(1,6):
		var a := PI * i / 12.
		rings.append([2.884 + .271 * sin(a),1.043 * cos(a),1.043 * tan(a) / .271])
	for sign: float in [-1.,1.]:
		var first := count
		for ring in rings:
			for i in SIDES:
				var a := TAU * sign * i / SIDES
				var radial := Vector3(0.,cos(a),sin(a))
				tool.set_normal((radial + X * sign * ring[2]).normalized())
				tool.add_vertex(BARREL + X * sign * ring[0] + radial * ring[1])
				count += 1
		tool.set_normal(X * sign)
		tool.add_vertex(BARREL + X * sign * 3.155)
		for i in SIDES:
			var a := first + i
			var b := first + (i + 1) % SIDES
			for j in rings.size() - 1:
				for n in [a, a + SIDES, b, b, a + SIDES, b + SIDES]:
					tool.add_index(n)
				a += SIDES
				b += SIDES
			for n in [a, count, b]:
				tool.add_index(n)
		count += 1
	return tool.commit()


static func lid(kit, tone: Color, p: Vector3, radius: float, sides: int) -> void:
	# Match the angular phase of Fittings.pipe. Two triangles per sheet
	# close the hatch without duplicate, zero-area center triangles.
	for i in range(0,sides,2):
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var c := TAU * (i + 2) / sides
		kit.sheet(tone,p,p + radius * (Z * cos(a) + X * sin(a)),
				p + radius * (Z * cos(b) + X * sin(b)),p + radius * (Z * cos(c) + X * sin(c)))


static func hardware() -> ArrayMesh:
	var kit := Fittings.new()
	# Raised service deck and sealed manway between the paired handrails.
	kit.block(STEEL, UP * 3.214, Vector3(1.78,.074,2.19))
	kit.pipe(IRON, UP * 3.25, UP * 3.385, .422)
	kit.pipe(RED, UP * 3.38, UP * 3.446, .466)
	lid(kit, RED, UP * 3.446, .466, 10)
	kit.pipe(STEEL, UP * 3.446, UP * 3.467, .327)
	lid(kit, STEEL, UP * 3.467, .327, 10)
	kit.block(IRON, UP * 3.496, Vector3(.285,.072,.074))
	kit.pipe(STEEL,Vector3(.622,3.23,.19),Vector3(.622,3.65,.19),.087,.087,8)
	kit.pipe(IRON,Vector3(.622,3.65,.19),Vector3(.622,3.72,.19),.16,.119,8)
	lid(kit,IRON,Vector3(.622,3.72,.19),.119,8)
	for i in 8:
		var p := Vector3(cos(i*TAU/8.),0.,sin(i*TAU/8.)) * .383
		kit.block(IRON,p + UP * 3.46,Vector3(.057,.047,.057))
	for side: float in [-1.,1.]:
		var end := X * side
		kit.block(STEEL, end * 3.07 + UP * 1.135, Vector3(.27,.075,2.2))
		kit.block(IRON, end * 3.04 + UP * 1.01, Vector3(.095,.25,2.24))
		kit.block(CAUTION,end * 3.184 + UP * 1.65,Vector3(.048,.048,1.96))
		kit.block(IRON, Z * side * 1.058 + UP * 1.134, Vector3(5.91,.085,.213))
		kit.block(STEEL,end * .813 + UP * 3.97,Vector3(.048,.048,2.04))
		kit.block(CAUTION,end * .813 + UP * 3.63,Vector3(.04,.038,2.04))
		for s: float in [-1.,1.]:
			kit.block(STEEL,end * 3.184 + UP * 1.38 + Z * .951 * s,Vector3(.05,.57,.05))
			kit.block(STEEL,end * .813 + UP * 3.61 + Z * 1.005 * s,Vector3(.053,.74,.053))
			kit.block(CAUTION,end * 2.753 + UP * 1.092 + Z * 1.166 * s,Vector3(.29,.077,.016))
			# Brake rig and axle journal straddling the baked wheel pair.
			kit.block(IRON,end * 1.86 + UP * .66 + Z * .815 * s,Vector3(1.18,.213,.139))
			for x in [1.45,2.26]:
				kit.block(STEEL,end * x + UP * .551 + Z * .86 * s,Vector3(.241,.234,.122))
		# A two-section ladder keeps the platform entrance clear.
		for x in [-.233,.233]:
			kit.block(STEEL,Vector3(x,2.16,1.092 * side),Vector3(.056,2.12,.054))
		for i in 7:
			kit.block(CAUTION if i == 6 else STEEL,Vector3(0.,1.36+i*.285,side*1.094),Vector3(.5,.044,.05))
	return kit.triangles.commit()
