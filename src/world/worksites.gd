extends RefCounted

# Secondary structures share the site's local ground samples and lifetime.
# Keep the open process aisle, drive-through road and spawn pads accessible.
const RUST := "884631"
const IRON := "453838"
const PIPE := "938474"
const YELLOW := "c48633"
const DUST := "a58c6f"
const SEAL := "37312b"
var layout
var kit
var seed_value: int
var rng := RandomNumberGenerator.new()


func foot(x: float,z: float) -> Vector3:
	return layout.location(x,z)


func bar(a: Vector3,b: Vector3,width: float,tone := IRON,kind := "steel") -> void:
	var axis := a.direction_to(b)
	var up := Vector3.RIGHT if absf(axis.y)>.96 else Vector3.UP
	var pose := Basis.looking_at(axis,up)
	if kind in ["drum","patinated"]:
		pose = pose*Basis(Vector3.RIGHT,PI*.5)
		kit.place(kind,(a+b)*.5,Vector3(width,a.distance_to(b),width),tone,pose)
	else:
		kit.place(kind,(a+b)*.5,Vector3(width,width,a.distance_to(b)),tone,pose)


func base(pos: Vector3,dims: Vector3,tone: String,style := "stone") -> void:
	kit.place(style,pos,dims,tone)
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = dims
	var hit := CollisionShape3D.new()
	hit.shape = shape
	body.position = pos
	body.add_child(hit)
	layout.root.add_child(body)


func build(site) -> void:
	layout = site
	kit = site.kit
	seed_value = site.site.hash()
	rng.seed = seed_value
	match site.site:
		"eden":
			preload("res://world/spillway.gd").new().build(self)
		"poseidon":
			refinery()
		"comanche_peak":
			reactors()
		"paluxy":
			rigging()
			preload("res://world/mineworks.gd").new().build(self)
			preload("res://world/crash_fan.gd").new().build(self)


func refinery() -> void:
	preload("res://world/tank_transfer.gd").new().build(self)
	for i in 4:
		var p := foot(-121.+i%2*21.,-43.+(i/2)*21.)
		cistern(p,7.2-i*.56,12.+sin(i*2.6)*2.,i)
	for i in 4:
		var p := foot(-46.-i*22.,-46.)
		var q := foot(-46.-(i+1)*22.,-46.)
		conduit(p,q,7.,.55)
	for i in 5:
		var p := foot(-24.-i*23.,15.)
		var q := foot(-24.-i*23.,37.)
		conduit(p,q,.92,.22)
	for i in 3:
		var p := foot(-108.-i*27.,-86.+i*17.)
		var q := foot(-135.-i*27.,-69.+i*17.)
		power(p,q,22.,i)
	for x in [-45.,-99.]:
		plume(foot(x,-83.)+Vector3.UP*43.3,22. if x== -45. else 15.,false)


func reactors() -> void:
	for x in [-53.,23.]:
		var footpoint := foot(x,-93.)
		for i in 20:
			var angle := i*TAU/20.
			var v := Vector3.RIGHT.rotated(Vector3.UP,angle)
			var w := v.rotated(Vector3.UP,TAU/20.)
			var a := footpoint+v*22.9-Vector3.UP
			var b := footpoint+w*22.9-Vector3.UP
			var top := footpoint+v*20.69+Vector3.UP*8.
			bar(b,top,.54,IRON)
			bar(a,b,.5,RUST)
			var cap := footpoint+v*17.68+Vector3.UP*58.42
			var next := footpoint+w*17.68+Vector3.UP*58.42
			bar(cap,next,.16,IRON)
			bar(cap,cap+Vector3.UP*1.15,.093,RUST)
			bar(cap+Vector3.UP*1.13,next+Vector3.UP*1.13,.106,RUST)
			if i%4==0:
				kit.place("beacon",cap+Vector3.UP*1.41,Vector3.ONE*.46,"fa3114")
		var p := foot(x-17.,-31.)
		var q := foot(x+16.,-31.)
		conduit(p,q,6.,.59)
		conduit(foot(x-2.,-71.),foot(x-2.,-58.),8.,1.34)
		base(foot(x+11.,-21.)+Vector3.UP*1.45,Vector3(16,5.5,7.6),"89745d")
		kit.place("steel",foot(x+11.,-21.)+Vector3.UP*4.36,Vector3(17,.42,8.25),RUST)
	for i in 5:
		var p := foot(58.+i*63.,-34.+i*8.)
		var q := foot(121.+i*63.,-26.+i*8.)
		power(p,q,27.,i)
	plume(foot(-53.,-93.)+Vector3.UP*51.,62.,true)


func rigging() -> void:
	# The headframe's hoist lines run back to the abutment, above the plank deck.
	for s in [-1.,1.]:
		var source := Vector3(-41.,30.6,-18.2+s)
		var tip := Vector3(-26.,24.,-26.+s)
		cable(source,tip,1.38,.067)
		cable(source,Vector3(-62.,24.6,-14.+s),1.12,.057)
	for i in 8:
		var x := -72.+i*3.27
		var z := -7.76+rng.randf_range(-.8,.8)
		var p := Vector3(x,19.43,z)
		var cap := p+Vector3(rng.randf_range(-.41,.48),rng.randf_range(1.55,2.98),.27)
		bar(p-Vector3.UP*1.78,cap,.17,IRON)
		if i%3:
			kit.place("steel",p+Vector3.UP*.84,Vector3(3.4,1.67,.11),RUST if i%2 else PIPE,Basis(Vector3.BACK,rng.randf_range(-.14,.18)))


func cistern(at: Vector3,radius: float,h: float,index: int) -> void:
	var tint: String = ["89776a","a78f7e","78432f","635651"][index]
	var dims := Vector3(radius*2.,h+2.,radius*2.)
	kit.place("drum",at+Vector3.UP*(h*.5-1.),dims,tint)
	var block := StaticBody3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = h+2.
	var hit := CollisionShape3D.new()
	hit.shape = shape
	block.position = at+Vector3.UP*(h*.5-1.)
	block.add_child(hit)
	layout.root.add_child(block)
	for y in [0.,h*.29,h*.54,h*.79,h-.14]:
		kit.place("drum",at+Vector3.UP*y,Vector3(radius*2.+.21,.22,radius*2.+.21),IRON)
	kit.place("drum",at+Vector3.UP*(h-.89),Vector3(radius*2.+.11,1.56,radius*2.+.11),RUST)
	kit.place("drum",at+Vector3.UP*(h+.4),Vector3(2.7,.86,2.7),PIPE)
	kit.place("drum",at+Vector3.UP*(h+.92),Vector3(3.1,.22,3.1),IRON)
	for i in 18:
		var u := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/18.)*(radius-.16)
		var v := u.rotated(Vector3.UP,TAU/18.)
		var p := at+Vector3.UP*(h+1.2)
		bar(p+u,p+u-Vector3.UP*1.2,.087,YELLOW)
		bar(p+u,p+v,.065,YELLOW)
		if i%3==0:
			bar(at+u*1.06-Vector3.UP,at+u*1.06+Vector3.UP*(h-.05),.193,PIPE,"drum")


func conduit(a: Vector3,b: Vector3,lift: float,r: float) -> void:
	var side := a.direction_to(b).cross(Vector3.UP).normalized()
	var top := Vector3.UP*lift
	for i in 3:
		var u := a.lerp(b,i*.5)
		var e := u+top-Vector3.UP*r*.59
		for side_sign in [-1.,1.]:
			var post: Vector3 = e+side*side_sign*(r*2.4)
			bar(post,post-Vector3.UP*(lift+1.9),r*.46,IRON)
		bar(e-side*r*2.55,e+side*r*2.55,r*.49,IRON)
	for i in [-1.,0.,1.]:
		var offset: Vector3 = top+side*i*r*1.57
		bar(a+offset,b+offset,r,PIPE if i else RUST,"drum")
		for u in [.05,.35,.65,.95]:
			var pos := a.lerp(b,u)+offset
			bar(pos,pos+a.direction_to(b)*r*.28,r*1.23,IRON,"drum")


func cable(a: Vector3,b: Vector3,drop: float,radius: float) -> void:
	var prev := a
	for j in range(1,13):
		var t := j/12.
		var step := a.lerp(b,t)-Vector3.UP*(drop*4.*t*(1.-t))
		bar(prev,step,radius,SEAL)
		prev = step


func power(p: Vector3,q: Vector3,h: float,index: int) -> void:
	var top := p+Vector3.UP*h
	for s in 4:
		var rot := Basis(Vector3.UP,s*PI*.5)
		for j in 5:
			var low := j/5.
			var high := (j+1)/5.
			var a := p.lerp(top,low)
			var b := p.lerp(top,high)
			var d := rot*Vector3(1.,0.,1.)
			var e := rot*Vector3(-1.,0.,1.)
			var v := a+d*(2.86-low*2.38)
			var w := b+d*(2.86-high*2.38)
			bar(v-Vector3.UP*(1. if j==0 else 0.),w,.213)
			bar(v,b+e*(2.86-high*2.38),.105,RUST)
			bar(v,a+e*(2.86-low*2.38),.114)
	for j in 2:
		var span := 5.9-1.8*j
		var mid := top-Vector3.UP*(4.7-4.*j)
		for s in [-1.,1.]:
			var arm: Vector3 = Vector3.BACK*span*s
			bar(mid,mid+arm,.21)
			bar(mid-Vector3.UP*1.96,mid+arm,.144)
			var insulator: Vector3 = mid+arm-Vector3.UP*.92
			bar(mid+arm,insulator,.193,DUST,"drum")
			if index<(2 if h<24 else 4):
				cable(insulator,insulator+q-p,2.9+j*.67,.07)


func plume(at: Vector3,h: float,steam: bool) -> void:
	var cloud := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2(h*1.3,h)
	cloud.mesh = plane
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/plume.gdshader")
	mat.set_shader_parameter("vapor",steam)
	cloud.material_override = mat
	cloud.position = at+Vector3.UP*h*.5
	cloud.visibility_range_end = 720.
	layout.root.add_child(cloud)
