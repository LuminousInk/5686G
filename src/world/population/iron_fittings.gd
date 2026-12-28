extends "res://world/towns/fittings.gd"

# Fittings vary from ordinary rusted sheet to glowing furnace mouths.
# Link lengths are measured along the chain, including the droop.
const Pennant = preload("res://world/cities/standards.gd")
const Emblem = preload("res://world/cities/iron_pour.svg")
const Batch = preload("res://world/static_batch.gd")
const Stock = preload("res://world/model_stock.gd")
const Parts = preload("res://world/cities/city_parts.gd")
const WELD := "a45c33"
const SOOT := "242126"
const RUM := "74301c"
const HAZARD := "c99b49"
const EMBER := "ff682a"
const STRAW := "edc779"
const DARK := "393433"
const RUSSET := ["7f543d","7f3f29","733524","562e26","634035","674034","474342"]
var site
var chains := Batch.new()
static var link: ArrayMesh


func open(yard,identity: int) -> void:
	site = yard
	start(site.art,Vector3.ONE)
	rng.seed = identity
	if not link:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		# A flattened shackle rather than a circular torus.
		for j in 12:
			var angle := j*TAU/12.
			var n := Vector3(cos(angle),sin(angle),0.)
			var center := n*.118+Vector3.UP*(.081 if j<6 else -.081)
			for i in 6:
				var theta := i*TAU/6.
				var normal := n*cos(theta)+Vector3.BACK*sin(theta)
				tool.set_normal(normal)
				tool.add_vertex(center+normal*.045)
		for j in 12:
			for i in 6:
				var a := j*6+i
				var b := j*6+(i+1)%6
				for v: int in [a,b,(b+6)%72,(b+6)%72,(a+6)%72,a]:
					tool.add_index(v)
		link = tool.commit()
	chains.template = link


func close() -> void:
	chains.publish(site.body,"IronLinks",k.material("steel"),153.)
	site = null
	k = null


func at(x: float,z: float,y := 0.) -> Vector3:
	return site.at(x,z)+Vector3.UP*y


func chain(a: Vector3,b: Vector3,bow: float,scale_by := 1.) -> void:
	var links := maxi(2,roundi((a.distance_to(b)+.206*bow)/(.318*scale_by)))
	var last := a
	for j in links:
		var t := (j+1.)/links
		var p := a.lerp(b,t)-Vector3.UP*bow*4.*t*(1.-t)
		var fall := last.direction_to(p)
		var roll := PI*.5*(j%2)+sin(j*1.24)*.21
		var axis := Basis(Quaternion(Vector3.UP,fall))*Basis(Vector3.UP,roll)
		var extent := Vector3(scale_by,last.distance_to(p)/.316,scale_by)
		chains.add(Transform3D(axis.scaled_local(extent),p.lerp(last,.5)),Color(RUSSET[(j+2)%7]))
		last = p


func insignia(p: Vector3,yaw: float,w: float,h: float,variant: int) -> void:
	var b := Basis(Vector3.UP,yaw)
	beam(p-b.x*w*.577,p+b.x*w*.577,.141,STEEL)
	for side: int in [-1,1]:
		var q := p+b.x*(w*.447*side)
		beam(q,q+Vector3(0,.472,0)-b.z*.491,.164,WELD)
		k.place("patinated",q,Vector3(.39,.13,.39),RUM)
	Pennant.hang(site.body,p,yaw,w,h,variant,Emblem,"IronPour")


func radiance(p: Vector3,range_m: float,power: float) -> void:
	var flame := OmniLight3D.new()
	flame.position = p
	flame.light_color = Color("ff722e")
	flame.light_energy = power
	flame.omni_range = range_m
	flame.distance_fade_enabled = true
	flame.distance_fade_begin = 62.
	flame.distance_fade_length = 38.
	site.body.add_child(flame)


func brazier(p: Vector3,r: float,lit: bool) -> void:
	var drum := p+Vector3.UP*.81*r
	k.place("patinated",drum,Vector3(1.31,1.71,1.31)*r,DARK)
	for j in 3:
		k.place("patinated",drum+Vector3.UP*(j-1)*.629*r,Vector3(1.411,.112,1.411)*r,WELD)
	for j in 13:
		var pole := Vector3.RIGHT.rotated(Vector3.UP,j*TAU/13.)
		var a := drum+pole*.664*r-Vector3.UP*.468*r
		var b := a+pole*.181*r+Vector3.UP*r*rng.randf_range(1.47,1.997)
		beam(a,b,.084*r,IRON)
		if j%3!=0:
			var size := Vector3(.23,.44+rng.randf()*.481,.241)*r
			k.place("beacon" if lit else "round",drum+pole*.422*r+Vector3.UP*.936*r,size,
				EMBER if lit else BLACK,Basis(Vector3.RIGHT,.157*j))
	var mouth := drum+Vector3.UP*.911*r
	k.place("patinated",mouth,Vector3(1.534,.164,1.534)*r,SOOT)
	if lit:
		k.place("lamp",mouth+Vector3.UP*.097*r,Vector3(.82,.141,.82)*r,STRAW)
		radiance(mouth+Vector3.UP*.588*r,5.628*r,4.281)


func cinders(x: float,z: float,radius: float,count: int) -> void:
	site.dust.gather(site,x,z,radius,3*count)
	for i in count:
		var q := Vector2(x,z)+Vector2.from_angle(rng.randf()*TAU)*radius*sqrt(rng.randf())
		var p := at(q.x,q.y)
		var d := rng.randf_range(.146,.834)
		var b := Basis.from_euler(Vector3(.23*rng.randfn(),rng.randf()*TAU,-.162))
		if i%5:
			k.place("scree"+str(i%4),p,Vector3(d,.687*d,.836*d),DARK,b)
		else:
			k.place("flaking",p+Vector3.UP*.071,Vector3(1.42*d,.213*d,.897*d),RUSSET[i%7],b)
			var start := p+b.x*.42*d
			beam(start,start+b.z*1.267*d+Vector3.UP*.483*d,.065,RUST)


func kiln_fence(a: Vector2,b: Vector2,bays: int,high: float,open_bay := -1) -> void:
	var last := Vector3.ZERO
	for j in bays+1:
		var q := a.lerp(b,float(j)/bays)
		var p := at(q.x,q.y)
		var pole := p+Vector3(.673*sin(j*4.38),high+rng.randf_range(-.121,2.644),.086*j)
		beam(p-Vector3.UP*.831,pole,.419,DARK)
		beam(p+Vector3(.62,-.42,.551),pole+Vector3(.59,.871,.242),.174,WELD)
		if j>0 and j!=open_bay:
			var arm := p-last
			var b0 := Basis(Vector3.UP,-atan2(arm.z,arm.x))
			var count := ceili(arm.length()/.779)
			for n in count:
				var spot := last.lerp(p,(n+.5)/count)
				var h := high*rng.randf_range(.63,1.12)
				var level := spot+Vector3.UP*(h*.389)
				k.place("flaking",level,Vector3(.911,h,.176),RUSSET[n%7],
					b0*Basis(Vector3.RIGHT,sin(j*1.87+n)*.134))
			for fraction in [.233,.616]:
				beam(last+Vector3.UP*high*fraction,p+Vector3.UP*high*fraction,.244,STEEL)
			beam(last,p+Vector3.UP*high*.819,.202,RUSSET[j%7])
			site.shape((p+last)*.5+Vector3.UP*high*.328,Vector3(arm.length(),high*.693,.398),b0)
		if j%3==2:
			insignia(pole,.32,1.867,4.63,j)
		else:
			cinders(q.x+.389,q.y+.34,1.893,7)
		last = p
