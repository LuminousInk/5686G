extends RefCounted

# Canyon Dam's upstream pool is separated from the dry downstream apron.
# All heights below are local to the same sector root as the tagged dam.
const Pool = preload("res://world/impoundment.gd")
const METAL := "515253"
const OXIDE := "91482b"
const ZINC := "839591"
const CREAM := "b7ac92"
const BARK := "503a31"
const CANOPY := ["78333b","af2a24","882031","be4728","a62c37","672b36"]
var site
var kit
var rig
var roots := StaticBody3D.new()
var rng := RandomNumberGenerator.new()


func build(works) -> void:
	rig = works
	kit = works.kit
	site = works.layout
	rng.seed = 63255
	roots.name = "CrimsonStand"
	site.root.add_child(roots)
	reservoir()
	var left: Vector3 = site.location(-18.,-51.)
	var right: Vector3 = site.location(48.,-51.)
	parapet(left,-1.)
	parapet(right,1.)
	var crown := maxf(left.y,right.y)+23.35
	var over := Vector3(15,crown,-51)
	rig.base(over,Vector3(13.7,1.31,6.),CREAM)
	for z in [-2.6,2.6]:
		rig.bar(over+Vector3(-7,1.83,z),over+Vector3(7,1.83,z),.14,OXIDE)
		for x in range(-6,7,2):
			var post := over+Vector3(x,1.82,z)
			rig.bar(post,post-Vector3.UP*1.26,.114,METAL)
	# The monitoring hut sits over the gate. The foot of the portal and
	# relay station below it remain accessible from the south.
	rig.base(over+Vector3.UP*2.69,Vector3(7.1,4.19,4.6),OXIDE,"steel")
	for i in range(-3,4):
		kit.place("steel",over+Vector3(i*.92,3.21,2.348),Vector3(.77,1.46,.1),"202c2c")
	kit.place("steel",over+Vector3(0,4.89,0),Vector3(8.4,.31,6.49),METAL)
	var mast := over+Vector3(1.,15.,1.)
	rig.bar(mast-Vector3.UP*10.4,mast,.17,OXIDE)
	for i in 4:
		var cp := mast-Vector3.UP*(i*1.33)
		rig.bar(cp-Vector3.RIGHT*(i*.44+.7),cp+Vector3.RIGHT*(i*.44+.7),.082,ZINC)
	kit.place("beacon",mast,Vector3(.26,.24,.26),"f79c47")
	var base := Vector3(14.,Pool.LEVEL-site.root.global_position.y,-75.)
	rig.cable(mast,base+Vector3.UP*6.,4.5,.11)
	rig.cable(mast,site.location(-48.,-48.)+Vector3.UP*18.,4.1,.098)
	for i in 168:
		grove(i)
	locks(crown)
	spring()


func parapet(anchor: Vector3,side: float) -> void:
	var edge := anchor+Vector3(0.,23.53,4.21)
	for i in 18:
		var a := edge+Vector3(i*3.-25.5,0,0)
		var b := a+Vector3.UP*1.14
		rig.bar(a-Vector3.UP*.33,b,.106,METAL)
		if i<17:
			rig.bar(b,b+Vector3.RIGHT*3.,.1,OXIDE)
			rig.bar(b-Vector3.UP*.65,b+Vector3(3,-.65,0),.08,ZINC)
		if rng.randf()<.36:
			continue
		# Vines cling to individual buttresses rather than spanning the gate.
		var last := a+Vector3.BACK*.45
		for j in rng.randi_range(7,16):
			var end := last+Vector3(rng.randf_range(-.26,.36),-1.29,.15)
			rig.bar(last,end,.135,BARK)
			var bough := Basis(Vector3.UP,rng.randf_range(-.56,.57))*Basis(Vector3.RIGHT,-.27)
			kit.place("sprig",end,Vector3(3.98,3.1,1.),CANOPY[rng.randi()%6],bough)
			last = end
	var g := edge+Vector3(20.*side,-19.,3.02)
	for j in 3:
		var a := g-Vector3.RIGHT*side*6.*j
		var b := a+Vector3.UP*15.
		rig.bar(a,b,2.79,OXIDE,"patinated")
		for k in 5:
			var c := a+Vector3.UP*(k*3.45)
			rig.bar(c,c+Vector3.UP*.31,2.98,ZINC,"patinated")
		rig.bar(b,b-Vector3.BACK*3.8,2.73,OXIDE,"patinated")
		rig.bar(a,a+Vector3.BACK*5.,2.71,METAL,"patinated")
	rig.bar(g+Vector3.UP*14.,g+Vector3(-16.*side,14.,0),.29,CREAM)
	var p := edge+Vector3(30.5*side,-24.,-4.)
	rig.base(p+Vector3.UP*11.,Vector3(6.6,26.8,11.),CREAM)
	rig.base(p+Vector3.UP*25.,Vector3(7.8,1.72,12.5),ZINC)
	rig.bar(p+Vector3.UP*25.,p+Vector3.UP*30.,.26,OXIDE)
	kit.place("beacon",p+Vector3.UP*30.,Vector3(.32,.52,.32),"eba742")


func reservoir() -> void:
	var y: float = Pool.LEVEL-site.root.global_position.y
	# All three upstream edges terminate inside the surveyed banks.
	var plane := PlaneMesh.new()
	plane.size = Vector2(232.,100.)
	var pool := MeshInstance3D.new()
	pool.mesh = plane
	pool.position = Vector3(11.,y,-104.)
	pool.material_override = water()
	site.root.add_child(pool)
	Pool.new().build(rig)
	var gate := Vector3(14.,y,-75.)
	kit.place("patinated",gate+Vector3.UP*1.45,Vector3(6.71,6.28,6.71),ZINC)
	rig.bar(gate,gate+Vector3.UP*8.76,.33,METAL)
	for i in 3:
		var p := Vector3(-23.,y+.66,-61.-6.*i)
		rig.bar(p-Vector3.UP*7.,p+Vector3.UP*1.44,.34,BARK)
		rig.bar(p+Vector3.RIGHT*2.-Vector3.UP*7.,p+Vector3.RIGHT*2.+Vector3.UP*1.44,.34,BARK)
		for j in 14:
			if rng.randf()<.16:
				continue
			kit.place("steel",p+Vector3(1.,-.38,-j*.419),Vector3(2.66,.19,.405),"714532")
	# A stranded skiff wedged against the old landing.
	var stern := Vector3(-26.,y-.2,-72.)
	for side: float in [-1.,1.]:
		rig.bar(stern+Vector3.RIGHT*side,stern+Vector3(side,0.,6.),.58,OXIDE)
		rig.bar(stern+Vector3(side,0.,6.),stern+Vector3(0,.41,8.),.56,ZINC)
	for i in 3:
		kit.place("steel",stern+Vector3(0,.14,1.8*i),Vector3(2.29,.19,.51),CREAM)


func grove(i: int) -> void:
	# Clear the intake stations, highway, underground relay and player spawns.
	var angle := i*2.4+rng.randf_range(-.38,.36)
	var radius := rng.randf_range(43.,163.)
	var x := radius*cos(angle)+3.
	var z := radius*sin(angle)*.72-22.
	if x> -67. and x<94. and z> -121. and z<17.:
		return
	var p: Vector3 = site.location(x,z)
	var local: Vector3 = p+site.root.global_position-site.world.position
	for lane in site.world.roads:
		if lane.nearby(local,3.45):
			return
	var h := rng.randf_range(8.2,23.)
	var drift := Vector3(rng.randf_range(-1.4,1.9),0,rng.randf_range(-1.6,1.6))
	var tip := p+Vector3.UP*h*.81+drift
	var thick := rng.randf_range(.93,1.65)
	rig.bar(p-Vector3.UP*2.,tip,thick,BARK,"drum")
	var solid := CollisionShape3D.new()
	var trunk := CylinderShape3D.new()
	trunk.radius = thick*.43
	trunk.height = h*.71
	solid.shape = trunk
	solid.position = p+Vector3.UP*(trunk.height*.5-.76)
	roots.add_child(solid)
	var hue: String = CANOPY[rng.randi()%CANOPY.size()]
	for j in 5:
		var radial := Basis(Vector3.UP,j*2.36+angle)
		var rot := radial*Basis(Vector3.RIGHT,rng.randf_range(.29,1.17))
		var bud := tip+radial*Vector3(h*.2,h*(.19-.068*j),0.)
		rig.bar(p.lerp(tip,.56),bud,thick*(.33+.081*sin(i+j)),BARK,"drum")
		var size := Vector3(h*.55,h*.49,1.)
		kit.place("sprig",bud,size,hue,rot)
		kit.place("sprig",bud,size*.96,CANOPY[(i+j)%6],Basis(Vector3.UP,1.41)*rot)
		kit.place("sprig",bud,size*.91,hue,radial*Basis(Vector3.RIGHT,1.39))


func water() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/river.gdshader")
	var waves := NoiseTexture2D.new()
	waves.seamless = true
	waves.as_normal_map = true
	waves.noise = FastNoiseLite.new()
	mat.set_shader_parameter("ripples",waves)
	mat.set_shader_parameter("spring",1.)
	return mat


func locks(crown: float) -> void:
	# A ribbed steel floodgate hangs above the original Vault 25 doorway.
	var seat: Vector3 = site.location(15.,-50.)
	var depth := crown-seat.y-11.
	var center := seat+Vector3(0.,11.+depth*.5,-1.)
	rig.base(center,Vector3(10.97,depth,3.6),METAL,"steel")
	for i in 9:
		var a := center+Vector3((i-4)*1.25,-depth*.5,1.92)
		rig.bar(a,a+Vector3.UP*depth,.52,OXIDE)
	for offset in [-.419,0.,.41]:
		var beam := center+Vector3(0.,depth*offset,2.24)
		rig.bar(beam-Vector3.RIGHT*5.8,beam+Vector3.RIGHT*5.8,.48,ZINC)
	var turbine: Vector3 = site.location(2.,-36.)
	for i in 3:
		var offset := Vector3(i*1.55-1.65,0.,-1.63)
		var high := turbine+offset+Vector3.UP*(9.75+sin(i*3.4)*3.)
		rig.bar(turbine+offset,high,1.16,OXIDE,"patinated")
		rig.bar(high-Vector3.UP,high-Vector3.UP*.56,1.29,CREAM,"patinated")
		if i==0:
			rig.plume(high,12.,true)
	for i in 4:
		kit.place("steel",turbine+Vector3(0.,.5+1.32*i,0.),Vector3(5.7,.41,6.47),METAL)
	for side in [-1.,1.]:
		var foot := turbine+Vector3(2.76*side,0.,2.73)
		rig.bar(foot,foot+Vector3.UP*6.7,.48,OXIDE)
		rig.cable(foot+Vector3.UP*6.7,center+Vector3(5.31*side,1.,3.),1.34,.069)


func bank_radius(t: float) -> Vector3:
	var r := 7.3+1.42*sin(t*3.)+.62*cos(t*7.)+.37*sin(t*13.)
	return Vector3(cos(t)*r,0.,sin(t)*r*1.17)


func spring() -> void:
	# Let the water disappear into fractured travertine at the old outfall.
	const Stone = preload("res://world/sediment.gd")
	const Batch = preload("res://world/static_batch.gd")
	const Plants = preload("res://world/dry_scrub.gd")
	var reeds := Batch.new()
	reeds.template = Plants.new().mesh(1)
	var ledges := [Batch.new(),Batch.new(),Batch.new()]
	for i in ledges.size():
		ledges[i].template = Stone.build(i,true)
	var origin: Vector3 = site.location(26.,-23.)+Vector3.UP*.48
	var edges := SurfaceTool.new()
	edges.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 96:
		var t := i*TAU/96.
		var v := bank_radius(t)
		edges.add_vertex(Vector3.ZERO)
		edges.add_vertex(v)
		edges.add_vertex(bank_radius((i+1)*TAU/96.))
		var pt := origin+v
		var at: Vector3 = site.location(pt.x,pt.z)
		at.y = minf(at.y,origin.y-.11)
		var yaw := Basis(Vector3.UP,-t)
		var m := rng.randf_range(.49,1.33)
		var height := origin.y-at.y+rng.randf_range(.03,.52)
		var dims := Vector3(1.41*m,height,1.48*m)
		ledges[i%3].add(Transform3D(yaw.scaled_local(dims),at),Color(.74,.82,.74))
		if sin(t*6.)>-.26:
			for j in 5:
				var stem := at+v.normalized()*rng.randf_range(.21,1.52)
				stem.y = site.location(stem.x,stem.z).y
				var d := rng.randf_range(.43,1.41)
				var spin := Basis(Vector3.UP,rng.randf()*TAU)
				reeds.add(Transform3D(spin.scaled_local(Vector3(d,d*1.39,d)),stem),Color(.52,.69,.43))
	edges.generate_normals()
	var pool := MeshInstance3D.new()
	pool.name = "MineralSpring"
	pool.mesh = edges.commit()
	pool.position = origin
	pool.material_override = water()
	site.root.add_child(pool)
	for i in 3:
		ledges[i].publish(site.root,"Travertine",Stone.material(),337.)
	reeds.publish(site.root,"Rushes",Plants.material(),195.)
	rig.plume(origin+Vector3(2.,0.,1.),6.5,true)
