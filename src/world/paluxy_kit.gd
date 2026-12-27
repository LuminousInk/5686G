extends RefCounted

const RUST := Color("92432b")
const OXIDE := Color("5b382a")
const BEAM := Color("765138")
const IRON := Color("353334")
const PAINT := Color("dc9529")
const ZINC := Color("8d8271")
const STONE := Color("bfa582")
const CHALK := Color("e2c8a4")
const SEAM := Color("8d6c51")
const CABLE := Color("292325")
const ID := Basis.IDENTITY
static var cubes := {}
var parent: StaticBody3D
var transforms: Array[Transform3D] = []
var colors := PackedColorArray()


func build(body: StaticBody3D, data: Dictionary) -> void:
	parent = body
	var arg: float = data.argument
	var size := Vector3(data.size[0],data.size[1],data.size[2])
	match data.section:
		"shelf": shelf(size,int(arg))
		"span": span(int(arg))
		"bent": bent(arg)
		"incline": incline(arg)
		"adit": adit()
		"headframe": tower()
		"shed": shed(arg)
		"barricade": barricade()
		"scrap": scrap(arg)
	if not body.get_meta("placeholder_pending"):
		return
	var root := body.get_node("VisualRoot")
	for child in root.get_children():
		child.free()
	var stone: bool = data.section in ["shelf","adit"]
	if not cubes.has(stone):
		var tile := BoxMesh.new()
		tile.size = Vector3.ONE
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE*(.09 if stone else .38)
		mat.albedo_texture = preload("res://world/materials/rock023_alb_ht.webp") if stone else preload("res://rendering/materials/iron_color.png")
		mat.albedo_color = Color(2.3,2.3,2.3)
		mat.roughness = .94 if stone else .77
		tile.material = mat
		cubes[stone] = tile
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = cubes[stone]
	batch.instance_count = transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i,transforms[i])
		batch.set_instance_color(i,colors[i])
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = batch
	visual.visibility_range_end = 680
	visual.visibility_range_end_margin = 35
	root.add_child(visual)


func box(p: Vector3, size: Vector3, tint: Color, basis := ID, solid := false) -> void:
	transforms.append(Transform3D(basis.scaled_local(size),p))
	colors.append(tint)
	if solid:
		var hit := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		hit.shape = shape
		hit.transform = Transform3D(basis,p)
		parent.add_child(hit)


func bar(a: Vector3, b: Vector3, h: float, w: float, tint: Color, solid := false) -> void:
	var x := a.direction_to(b)
	var z := x.cross(Vector3.UP).normalized()
	box((a+b)*.5,Vector3(a.distance_to(b)+.02,h,w),tint,Basis(x,z.cross(x),z),solid)


func shelf(size: Vector3, index: int) -> void:
	# Set the cap flush with the deck. Offset bands recede toward the road.
	var h := size.y
	var phase := float(index)*1.31
	box(Vector3(0,-h*.5,0),size,STONE,ID,true)
	for i in 6:
		var thick := h/6.
		var angle := sin(i*1.6+phase)
		box(Vector3(angle*.9,-(i+.53)*thick,0),Vector3(size.x+1.3+angle,thick*.93,size.z+.75),
			[CHALK,SEAM,STONE,CHALK,SEAM,STONE][i],Basis(Vector3.UP,angle*.115))
		box(Vector3(angle,-(i+.94)*thick,0),Vector3(size.x+2.1,.33,size.z+1.7),SEAM,
			Basis(Vector3.UP,angle*.09))


func sag(u: float) -> float:
	return -1.8*(1.-u*u)


func span(i: int) -> void:
	var u := i/8.-1.
	var v := u+.125
	var a := Vector3(-1.25,sag(u),0)
	var b := Vector3(1.25,sag(v),0)
	bar(a-Vector3.UP*.13,b-Vector3.UP*.13,.24,2.8,OXIDE,true)
	for j in 5:
		var p := a.lerp(b,(j+.5)/5.)
		box(p,Vector3(.474,.055,2.72),[RUST,ZINC,OXIDE][(i+j)%3],Basis(Vector3.BACK,atan2(b.y-a.y,2.5)))
	for side in [-1,1]:
		var delta := Vector3(0,0,side*1.31)
		bar(a+delta,b+delta,.3,.14,PAINT if i%4==0 else IRON,true)
		var low := a+delta+Vector3.UP*1.12
		var high := b+delta+Vector3.UP*1.12
		var mid := low.lerp(high,.5)-Vector3.UP*.11
		bar(low,mid,.055,.055,CABLE)
		bar(mid,high,.055,.055,CABLE)
		bar(low-Vector3.UP*.45,high-Vector3.UP*.45,.045,.045,OXIDE,true)
		var top := Vector3(-1.25,4.4*u*u+.12,delta.z)
		bar(top,Vector3(1.25,4.4*v*v+.12,delta.z),.106,.106,IRON)
		box((a+delta+top)*.5,Vector3(.071,top.y-a.y,.071),CABLE)
		box(a+delta+Vector3.UP*.53,Vector3(.115,1.16,.115),RUST)


func bent(side: float) -> void:
	for sign_z in [-1,1]:
		var z: float = sign_z*1.54
		box(Vector3(0,2.55,z),Vector3(.42,5.1,.42),BEAM,ID,true)
		for y in [.45,3.8,4.75]:
			box(Vector3(0,y,z),Vector3(.5,.24,.5),IRON)
		bar(Vector3(0,3.65,z),Vector3(side*2.5,.1,z),.24,.24,BEAM)
		bar(Vector3(side,4.52,sign_z*1.31),Vector3(side*5.5,.1,sign_z*2.1),.1,.1,IRON)
	box(Vector3(0,4.5,0),Vector3(.5,.54,4.18),BEAM)
	box(Vector3(0,3.87,0),Vector3(.28,.65,2.75),PAINT)
	for j in range(-3,4):
		box(Vector3(0,3.86,j*.37),Vector3(.3,.71,.15),IRON,Basis(Vector3.RIGHT,.39))


func incline(drop: float) -> void:
	var end := Vector3(0,drop,37)
	bar(Vector3.DOWN*.18,end+Vector3.DOWN*.18,.34,2.94,RUST,true)
	for side in [-1,1]:
		var ledge := Vector3(1.36*side,0,0)
		for y in [0.,.58,1.1]:
			var rail: Vector3 = ledge+Vector3.UP*y
			bar(rail,end+rail,.12,.13,IRON if y<1 else PAINT,true)
		for j in 11:
			var p := end*j*.1+ledge
			box(p+Vector3.UP*.51,Vector3(.12,1.18,.12),IRON)
			if j%2==1:
				var h := p.y+21.
				box(p+Vector3.DOWN*h*.5,Vector3(.25,h,.25),BEAM)
	for j in 46:
		box(end*(j+.5)/46.,Vector3(2.58,.053,.21),OXIDE,Basis(Vector3.RIGHT,atan2(-drop,37)))


func adit() -> void:
	for side in [-1,1]:
		box(Vector3(-9,6,side*8.8),Vector3(20,16,12),STONE,ID,true)
		for j in 6:
			box(Vector3(-9,j*2.65+.74,side*9.6),Vector3(21+sin(j)*2,2.81,12.6),
				CHALK if j%2 else STONE,Basis(Vector3.UP,.09*sin(j)))
	box(Vector3(-9,10.1,0),Vector3(19,10,14),STONE,ID,true)
	box(Vector3(-8,-.25,0),Vector3(20,.5,6),SEAM,ID,true)
	box(Vector3(-16,2.6,0),Vector3(1,5.2,6),CABLE,ID,true)
	for x in [2.,-2.,-6.,-10.,-14.]:
		for side in [-1,1]:
			box(Vector3(x,2.43,side*2.48),Vector3(.44,4.87,.44),BEAM,ID,true)
		box(Vector3(x,4.68,0),Vector3(.53,.47,6.3),BEAM)
	for z in [-.69,.69]:
		box(Vector3(-6,.08,z),Vector3(20,.12,.11),IRON)
	for i in 18:
		box(Vector3(3-i,.03,0),Vector3(.21,.09,2.1),BEAM)
	box(Vector3(2.1,5.55,0),Vector3(.3,1.14,6.3),PAINT)
	if parent.get_meta("placeholder_pending"):
		var signboard := Label3D.new()
		signboard.text = "PALUXY   /   No. 7"
		signboard.font_size = 84
		signboard.pixel_size = .007
		signboard.modulate = Color("33241c")
		signboard.outline_size = 0
		signboard.rotation.y = PI*.5
		signboard.position = Vector3(2.29,5.55,0)
		parent.add_child(signboard)


func tower() -> void:
	for i in 4:
		var basis := Basis(Vector3.UP,i*PI*.5)
		box(basis*Vector3(1.7,5,1.7),Vector3(.26,10,.26),BEAM,ID,true)
		for y in [0,4]:
			for side in [-1,1]:
				bar(basis*Vector3(-1.7*side,y,1.7),basis*Vector3(1.7*side,y+4,1.7),.16,.16,RUST)
		box(basis*Vector3(0,8.8,1.7),Vector3(3.6,1.4,.15),RUST,basis)
		box(basis*Vector3(0,8.7,2.5),Vector3(5,.1,.1),PAINT,basis)
	box(Vector3(0,8,0),Vector3(5.2,.3,5.2),IRON,ID,true)
	box(Vector3(0,10.42,0),Vector3(4.9,.25,4.9),ZINC,Basis(Vector3.BACK,-.18))
	box(Vector3(-1,11.6,0),Vector3(.12,5.3,.12),IRON)
	box(Vector3(-1,13.45,1.27),Vector3(.07,1.26,2.5),RUST)


func shed(side: float) -> void:
	for end in [-1,1]:
		box(Vector3(end*5.85,2.1,0),Vector3(.24,4.2,7),RUST,ID,true)
		box(Vector3(end*5.85,2,side*-3.3),Vector3(.34,4.5,.34),BEAM)
	box(Vector3(0,1.78,3.4*side),Vector3(12,3.56,.25),ZINC,ID,true)
	var roof := Basis(Vector3.RIGHT,.16*side)
	box(Vector3(0,4.1,0),Vector3(13,.2,8.5),RUST,roof,true)
	for i in range(-9,10):
		box(Vector3(i*.68,4.23,0),Vector3(.062,.11,8.51),OXIDE,roof)
	box(Vector3(0,3.56,-3.3*side),Vector3(12,.93,.28),BEAM)
	box(Vector3(-1.7,1.55,-3.3*side),Vector3(8.2,3.1,.2),ZINC,ID,true)
	for i in range(-5,3):
		box(Vector3(i,1.55,-3.3*side),Vector3(.11,3.08,.25),OXIDE)


func barricade() -> void:
	for i in range(-6,7):
		box(Vector3(i,1.1,0),Vector3(.9,2.2+sin(i*4.)*.34,.22),ZINC if i%2 else RUST,
			Basis(Vector3.BACK,.13*sin(i)),true)
	for side in [-1,1]:
		box(Vector3(0,1.24,side*.18),Vector3(13,.19,.16),BEAM)


func scrap(angle: float) -> void:
	var turn := Basis(Vector3.UP,angle*1.8)
	box(Vector3(0,.44,0),Vector3(2.8,.88,1.6),RUST,turn,true)
	for i in 8:
		box(turn*Vector3(.32,1.05,.13),Vector3(1.72,.21,1.38),IRON,turn*Basis(Vector3.BACK,i*PI/8))
	for i in 4:
		box(turn*Vector3(.32,1.05,0),Vector3(1.88,.18,1.54),PAINT,turn*Basis(Vector3.BACK,i*PI/4))
	box(turn*Vector3(.32,1.05,0),Vector3(.44,.44,2.2),OXIDE,turn)
	bar(turn*Vector3(-1.3,.4,0),turn*Vector3(-.2,1.76,0),.26,.32,ZINC)
