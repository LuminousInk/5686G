extends RefCounted

# A homestead is rooted once on a surveyed sector. All of its buildings,
# imported props and Jolt solids share the same rotated coordinate frame.
const Kit = preload("res://world/civic.gd")
const Parts = preload("res://world/cities/city_parts.gd")
const Stock = preload("res://world/model_stock.gd")
const Flags = preload("res://world/cities/ranger_post.gd")
const Service = preload("res://world/rangers/commissary.gd")
const IRON := "46362f"
const PIPE := "8c5336"
const CREAM := "deb77a"
const TEAL := "294f4e"
var body := StaticBody3D.new()
var art := Kit.new()
var salvage := {}
var world
var datum: Vector3
var rotation: Basis
var rng := RandomNumberGenerator.new()
var cache := {}
var timbers := preload("res://world/static_batch.gd").new()
static var timber_finish: ShaderMaterial


func begin(corridor,parent: Node3D,title: String,origin: Vector3,yaw: float) -> void:
	world = corridor
	datum = origin
	body.name = title
	body.position = origin-parent.global_position
	body.rotation.y = yaw
	rotation = body.basis
	parent.add_child(body)
	rng.seed = title.hash()
	timbers.template = BoxMesh.new()
	salvage = {"body":body,"parts":{}}
	Parts.ready()


func at(x: float,z: float) -> Vector3:
	var v := datum+rotation*Vector3(x,0,z)-Vector3(world.position)
	return Vector3(x,world.relief.grade(v.x,v.z,cache)-datum.y,z)


func shape(p: Vector3,d: Vector3,basis := Basis.IDENTITY) -> void:
	var box := BoxShape3D.new()
	box.size = d
	var owner := body.create_shape_owner(body)
	body.shape_owner_set_transform(owner,Transform3D(basis,p))
	body.shape_owner_add_shape(owner,box)


func part(style: String,p: Vector3,d: Vector3,tint: String,basis := Basis.IDENTITY,solid := false) -> void:
	if style=="board":
		timbers.add(Transform3D(basis.scaled_local(d),p),Color(tint))
	else:
		art.place(style,p,d,tint,basis)
	if solid:
		shape(p,d,basis)


func beam(a: Vector3,b: Vector3,r: float,tint: String,style := "steel") -> void:
	if a.is_equal_approx(b):
		return
	var align := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	part(style,(a+b)*.5,Vector3(r,a.distance_to(b),r),tint,align)


func wire(a: Vector3,b: Vector3,sag := 1.28,r := .045) -> void:
	var last := a
	for i in range(1,11):
		var t := .1*i
		var point := a.lerp(b,t)-Vector3.UP*4.*sag*t*(1.-t)
		beam(last,point,r,"322925","drum")
		last = point


func plank_sign(at_sign: Vector3,text: String,w: float,background: String,yaw := 0.,h := .78) -> void:
	var front := Basis(Vector3.UP,yaw)
	part("steel",at_sign,Vector3(w,h,.14),background,front)
	for s: float in [-1.,1.]:
		part("steel",at_sign+front*Vector3(0,s*(h*.5-.037),.075),Vector3(w+.08,.055,.044),CREAM,front)
		for sy: float in [-1.,1.]:
			part("round",at_sign+front*Vector3(s*(w*.5-.097),sy*(h*.5-.12),.085),Vector3.ONE*.057,PIPE)
	var label := Label3D.new()
	label.name = "HandLettering"
	label.font = preload("res://addons/phantom_camera/fonts/Nunito-Black.ttf")
	label.text = text
	label.font_size = 90
	label.outline_size = 2
	label.modulate = Color("ffdfa3")
	var dims := label.font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,90)
	label.pixel_size = minf((w-.38)/dims.x,.79*h/dims.y)
	label.position = at_sign+front.z*.106
	label.basis = front
	label.visibility_range_end = 236.
	body.add_child(label)


func poster(p: Vector3,side := 1.,size := 1.,yaw := 0.) -> void:
	var standard := Node3D.new()
	standard.transform = Transform3D(Basis(Vector3.UP,yaw),p)
	body.add_child(standard)
	Flags.bunting(standard,side)
	var banner: MeshInstance3D = standard.get_child(0)
	banner.position = Vector3.DOWN*(2.29*size)
	banner.scale = Vector3.ONE*size
	beam(p-standard.basis.x*size,p+standard.basis.x*size,.068,IRON)


func lamp(p: Vector3) -> void:
	part("steel",p,Vector3(.53,.17,.38),IRON)
	part("lamp",p-Vector3.UP*.106,Vector3(.445,.084,.293),"f4ae62")
	for j in range(-2,3):
		part("steel",p+Vector3(.086*j,-.112,.141),Vector3(.012,.15,.024),IRON)


func piece(id: String,p: Vector3,metres: float,yaw := 0.,solid := false,vertical := false) -> bool:
	var span := Parts.dimensions(id)
	var denominator := span.y if vertical else maxf(span.x,span.z)
	if denominator<.001:
		return false
	var b := Basis(Vector3.UP,yaw).scaled_local(Vector3.ONE*metres/denominator)
	return Parts.add(salvage,id,Transform3D(b,p),Color(.84,.79,.722),solid)


func rail(a: Vector2,b: Vector2,iron := false,high := 1.26) -> void:
	var count := maxi(1,ceili(a.distance_to(b)/2.81))
	var last := Vector3.ZERO
	var material := "steel" if iron else "board"
	for i in count+1:
		var p := a.lerp(b,float(i)/count)
		var post := at(p.x,p.y)
		var h := high+rng.randf_range(-.045,.111)
		part(material,post+Vector3.UP*(h*.5-.067),Vector3(.141,h+.29,.153),PIPE)
		if i>0:
			for t: float in [.32,.64,.89]:
				var lift := Vector3.UP*(high*t)
				beam(last+lift,post+lift,.077 if iron else .115,IRON if iron else "927353",material)
			var d := post-last
			var align := Basis(Vector3.UP,atan2(d.x,d.z))
			shape((last+post)*.5+Vector3.UP*high*.5,Vector3(.18,high,d.length()),align)
		last = post


func shade(x: float,z: float,w: float,d: float,h: float,tint: String) -> Vector3:
	var top := at(x,z)+Vector3.UP*h
	for sx: float in [-.48,.48]:
		for sz: float in [-.48,.48]:
			var foot := at(x+w*sx,z+d*sz)
			var mount := top+Vector3(w*sx,-sz*.55,d*sz)
			beam(foot-Vector3.UP*.19,mount,.142,IRON)
			shape((mount+foot)*.5,Vector3(.16,mount.y-foot.y,.16))
			beam(mount-Vector3.UP*.73,mount-Vector3(sx*1.72,0.,0.),.065,PIPE)
	part("steel",top,Vector3(w+.45,.088,d+.32),tint,Basis(Vector3.RIGHT,.55/d))
	for s: float in [-1.,1.]:
		part("board",top+Vector3(0,-s*.276,d*.48*s),Vector3(w+.38,.19,.19),"725c46")
	for i in ceili(w/.273):
		part("steel",top+Vector3(i*.273-w*.5,.045,0),Vector3(.024,.058,d+.36),PIPE,Basis(Vector3.RIGHT,.55/d))
	return top


func finish() -> void:
	if not timber_finish:
		timber_finish = ShaderMaterial.new()
		timber_finish.shader = preload("res://world/rangers/lumber.gdshader")
		timber_finish.set_shader_parameter("wear",preload("res://world/materials/dirty_concrete_height.webp"))
		timber_finish.set_shader_parameter("spall",preload("res://world/materials/damaged_plaster_normal.webp"))
	var root := Node3D.new()
	body.add_child(root)
	art.publish(root,"wayfinding",Vector3.ONE)
	timbers.publish(body,"CedarBoards",timber_finish,362.)
	Parts.publish(salvage)
