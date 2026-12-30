class_name YardPear
extends RefCounted

# A clump of prickly pear: flat pads growing off the edges of older pads, a few with fruit along the rim.
const RINGS := 5
const SIDES := 12


static func clump(dice: RandomNumberGenerator) -> Array:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var a := TAU*i/7+dice.randf()*.6
		var foot := Transform3D(Basis(Vector3.UP,a)*Basis(Vector3.RIGHT,dice.randf_range(.1,.65)),Vector3(sin(a),0,cos(a))*dice.randf_range(.05,.38))
		grow(tool,foot,dice.randf_range(.15,.19),3,dice)
	tool.generate_normals()
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.roughness = .72
	skin.backlight_enabled = true
	skin.backlight = Color(.10,.12,.03)
	return [[tool.commit(),Transform3D(),skin]]


static func grow(tool: SurfaceTool, at: Transform3D, size: float, left: int, dice: RandomNumberGenerator) -> void:
	var tone := Color("6f7a45").lerp(Color("8f8a4c"),dice.randf()).lerp(Color("9a7a4a"),.5 if dice.randf()<.15 else 0.0)
	pad(tool,at,Vector3(size*.82,size,size*.13),tone)
	if left<=0:
		return
	for i in dice.randi_range(1,3 if left>1 else 2):
		var lean := dice.randf_range(-1.05,1.05)
		var rim := at*Vector3(sin(lean)*size*.80,size+cos(lean)*size*.95,0)
		var turn := at.basis*Basis(Vector3.BACK,-lean*.75)*Basis(Vector3.UP,dice.randf_range(-.9,.9))*Basis(Vector3.RIGHT,dice.randf_range(-.3,.3))
		if left==1 and dice.randf()<.45:
			pad(tool,Transform3D(turn,rim),Vector3(.022,.034,.022),Color("8e2f3c"))
		else:
			grow(tool,Transform3D(turn,rim),size*dice.randf_range(.78,.98),left-1,dice)


# An egg-shaped cushion standing on its narrow end.
static func pad(tool: SurfaceTool, at: Transform3D, size: Vector3, tone: Color) -> void:
	var spots := []
	for r in RINGS+1:
		var v := PI*r/RINGS
		for s in SIDES:
			var a := TAU*s/SIDES
			var wide := sin(v)*(1.0-.22*cos(v))
			spots.append(at*Vector3(cos(a)*wide*size.x,size.y*(1-cos(v)),sin(a)*wide*size.z))
	for r in RINGS:
		for s in SIDES:
			var a := r*SIDES+s
			var b := r*SIDES+(s+1)%SIDES
			tool.set_color(tone.lightened(.05*r/RINGS))
			for k in [a,a+SIDES,b,b,a+SIDES,b+SIDES]:
				tool.add_vertex(spots[k])
