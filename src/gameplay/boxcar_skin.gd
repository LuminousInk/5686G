extends RefCounted

# Three replaceable batches, the stationary car and two independently moving leaves.
const TURQUOISE := Color("3e9693")
const PATINA := Color("538684")
const RUST := Color("a55530")
const STEEL := Color("484744")
const DARK := Color("302b29")
const EDGE := Color("827365")
const YELLOW := Color("e2aa45")
const GLASS := Color("ffbe6400")
var steel := ShaderMaterial.new()
var cube := BoxMesh.new().get_mesh_arrays()
var st := SurfaceTool.new()


func plate(at: Vector3, size: Vector3, tint: Color, tilt := 0.) -> void:
	var spin := Basis(Vector3.BACK,tilt)
	st.set_color(tint)
	for i in cube[Mesh.ARRAY_INDEX]:
		st.set_normal(spin*cube[Mesh.ARRAY_NORMAL][i])
		st.add_vertex(at+spin*(cube[Mesh.ARRAY_VERTEX][i]*size))


func finish(parent: Node3D, id: String) -> void:
	var group := MeshInstance3D.new()
	group.name = id
	group.mesh = st.commit()
	group.material_override = steel
	parent.add_child(group)


func stencil(parent: Node3D, text: String, at: Vector3, scale: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 82
	label.pixel_size = scale
	label.outline_size = 0
	label.modulate = Color("f5dcb0")
	label.shaded = true
	label.double_sided = false
	label.rotation.y = PI if at.z<0 else 0.
	label.position = at
	label.visibility_range_end = 95
	parent.add_child(label)


func build(parent: Node3D) -> void:
	steel.shader = preload("res://gameplay/boxcar_steel.gdshader")
	steel.set_shader_parameter("iron",preload("res://rendering/materials/iron_color.png"))
	steel.set_shader_parameter("orm",preload("res://rendering/materials/iron_orm.png"))
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The former freight compartment is now a lookout above the passage.
	plate(Vector3(0,5.52,0),Vector3(10.62,2.65,2.46),TURQUOISE)
	plate(Vector3(0,4.10,0),Vector3(10.94,.32,2.86),DARK)
	plate(Vector3(0,6.86,0),Vector3(10.87,.17,2.72),RUST)
	plate(Vector3(0,6.98,0),Vector3(10.72,.13,2.07),STEEL)
	for i in range(-9,10):
		plate(Vector3(i*.56,7.05,0),Vector3(.044,.08,2.06),EDGE)
	for side in [-1,1]:
		for y in [4.34,6.69]:
			plate(Vector3(0,y,side*1.26),Vector3(10.7,.13,.10),RUST)
		for i in range(-14,15):
			plate(Vector3(i*.368,5.48,side*1.26),Vector3(.063,2.22,.078),PATINA if i%6 else RUST)
		for x in [-3.42,3.42]:
			plate(Vector3(x,5.75,side*1.32),Vector3(1.72,.78,.11),RUST)
			plate(Vector3(x,5.76,side*1.39),Vector3(1.60,.61,.07),DARK)
			for offset in [-.53,0.,.53]:
				plate(Vector3(x+offset,5.76,side*1.44),Vector3(.048,.65,.04),STEEL)
			plate(Vector3(x,6.16,side*1.36),Vector3(1.86,.07,.21),EDGE)
		plate(Vector3(0,5.48,side*1.33),Vector3(3.48,2.24,.11),STEEL)
		plate(Vector3(0,5.48,side*1.40),Vector3(3.25,2.02,.06),PATINA)
		stencil(parent,"BRAZOS",Vector3(0,5.72,side*1.44),.0078)
		stencil(parent,"YARD    •    06",Vector3(0,5.08,side*1.44),.004)
		tower(side)
	# Salvaged ladder on the lookout end.
	for x in [-5.08,-4.54]:
		plate(Vector3(x,5.48,1.39),Vector3(.071,2.88,.08),YELLOW)
	for i in 9:
		plate(Vector3(-4.81,4.32+i*.3,1.40),Vector3(.58,.06,.08),EDGE)
	finish(parent,"CarAndTowers")
	for side in [-1,1]:
		leaf(parent,side)


func tower(side: int) -> void:
	var x := side*4.01
	plate(Vector3(x,1.97,-.13),Vector3(2.78,3.94,2.03),STEEL)
	for face in [-1,1]:
		var z: float = .93 if face==1 else -1.18
		for i in 12:
			plate(Vector3(x-1.21+i*.22,2,z),Vector3(.12,3.44,.08),RUST if i%4==0 else EDGE)
		for y in [.23,1.94,3.72]:
			plate(Vector3(x,y,z+.05*face),Vector3(2.82,.17,.09),DARK)
		for h in [1.04,2.84]:
			plate(Vector3(x,h,z+.08*face),Vector3(3.05,.15,.08),RUST,(.52 if h<2 else -.52)*side)
	for offset in [-1.26,1.26]:
		plate(Vector3(x+offset,1.94,-.14),Vector3(.22,3.88,2.28),RUST)
	plate(Vector3(x, .22,-.14),Vector3(2.89,.44,2.32),EDGE)
	plate(Vector3(side*2.52,4.12,1.4),Vector3(.77,.36,.14),DARK)
	plate(Vector3(side*2.52,4.1,1.48),Vector3(.53,.21,.05),GLASS)


func leaf(parent: Node3D, side: int) -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := side*1.31
	plate(Vector3(x,1.96,1.19),Vector3(2.6,3.81,.14),DARK)
	for face in [-1,1]:
		var z: float = 1.19+face*.085
		for i in 11:
			var tint := [EDGE,STEEL,RUST,DARK,STEEL][(i+side+1)%5] as Color
			plate(Vector3(x-1.16+i*.23,1.97,z),Vector3(.205,3.67,.045),tint)
		for h in [.23,1.96,3.68]:
			plate(Vector3(x,h,z+.05*face),Vector3(2.57,.16,.1),EDGE)
			for n in 6:
				plate(Vector3(x-1.08+n*.43,h,z+.11*face),Vector3(.067,.067,.052),DARK)
		for h in [1.09,2.82]:
			plate(Vector3(x,h,z+.044*face),Vector3(2.73,.16,.072),RUST,side*(.58 if h<2 else -.58))
		plate(Vector3(side*.11,1.97,z+.10*face),Vector3(.17,3.81,.08),YELLOW)
		for i in 9:
			plate(Vector3(side*.11,.29+i*.42,z+.15*face),Vector3(.2,.16,.025),DARK,.37*side)
		plate(Vector3(side*.36,1.46,z+.16*face),Vector3(.09,.51,.09),EDGE)
	finish(parent,"LeafLeft" if side<0 else "LeafRight")
