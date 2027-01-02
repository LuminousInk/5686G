extends RefCounted

# A four-point sail with its own cut, seams and torn lee edge. Clamp points
# are in the parent frame, starting at the rear left, then proceeding clockwise.
const COLS := 30
const ROWS := 20
static var canvas: ShaderMaterial


static func stretch(parent: Node3D,a: Vector3,b: Vector3,c: Vector3,d: Vector3,
		hue: String,key: int,sag := .58,fray := 3) -> void:
	if not canvas:
		canvas = ShaderMaterial.new()
		canvas.shader = preload("res://world/population/duck.gdshader")
		canvas.set_shader_parameter("grit",preload("res://world/materials/dirt_aerial_03_height.webp"))
	var st := SurfaceTool.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 37154+key
	var basis := Color(hue)
	var gap := rng.randi_range(6,COLS-6)
	var seam := rng.randi_range(6,COLS-11)
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in COLS+1:
		var u := float(i)/COLS
		var hem := sin(PI*u)
		var rip := pow(maxf(.0,1.-absf(i-gap)/3.75),1.31)
		for j in ROWS+1:
			var v := float(j)/ROWS
			var wind := sin(v*PI)
			var billow := .77*hem+.48*wind+.18*cos(6.*u+key)*wind
			var corner := pow(maxf(hem,wind),.64)
			var ridge := sin(u*42.+v*3.1+sin(v*7.+key))*.052+cos(u*13.2-v*2.)*.117
			var p := a.lerp(b,u).lerp(d.lerp(c,u),v)
			p.y += corner*ridge-sag*billow
			p += (b-a).normalized()*(.31-u)*.31*wind
			p += (d-a).normalized()*(.36-v)*.46*hem
			var shade := .86+.12*corner+.06*wind+rng.randf_range(-.031,.039)
			if i==seam or j==7 or j==15:
				p.y += .033
				shade *= .709
			if i<1 or i==COLS or j<1 or j==ROWS:
				shade *= .72
			if j>ROWS-4:
				p.y -= rip*(j-ROWS+4.)*.029*fray
				p.z += hem*rng.randf_range(-.066,.048)
			if i>seam and i<seam+6 and j>=8 and j<=14:
				shade *= .73
			st.set_color(Color(basis.r*shade,basis.g*shade,basis.b*shade))
			st.set_uv(Vector2(u,v))
			st.add_vertex(p)
	for i in COLS:
		var torn := int(fray*maxf(.0,1.-absf(gap-i)/2.42)*rng.randf_range(.9,2.09))
		for j in ROWS-torn:
			var k := i*(ROWS+1)+j
			var next := k+ROWS+1
			for idx: int in [k,next,next+1,k,next+1,k+1]:
				st.add_index(idx)
	st.generate_normals()
	var sail := MeshInstance3D.new()
	sail.name = "StitchedCanvas"
	sail.mesh = st.commit()
	sail.material_override = canvas
	sail.visibility_range_end = 232.
	parent.add_child(sail)
