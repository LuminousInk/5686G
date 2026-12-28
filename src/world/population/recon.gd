extends "res://world/towns/fittings.gd"

# The recon detachments share insignia, shutter lamps and concertina.
# Sections use their own grade. The bridge crew works from the shoulders.
const Pennant = preload("res://world/cities/standards.gd")
const Signet = preload("res://world/cities/recon_crest.svg")
const Stock = preload("res://world/model_stock.gd")
const Cast = preload("res://world/population/cast.gd")
const INK := "243544"
const SLATE := "365471"
const PALE := "89a7b8"
const MEDAL := "bbb591"
const SOOT := "373430"
const OXIDE := "86472c"
const MOSS := "6b6a50"
const FLAKE := ["5a564a","6f705b","43617a","67422d","675039","433d38"]
var site
var bags := preload("res://world/population/revetment.gd").new()


func open(yard,value: int) -> void:
	site = yard
	start(yard.art,Vector3.ONE)
	rng.seed = value


func close() -> void:
	bags.finish(site.body)
	k = null
	site = null


func at(x: float,z: float,dy := 0.) -> Vector3:
	var a: Vector3 = site.at(x,z)
	return a+Vector3.UP*dy


func ensign(top: Vector3,yaw: float,w: float,h: float,n: int) -> void:
	var right := Vector3.RIGHT.rotated(Vector3.UP,yaw)
	beam(top-right*w*.62,top+right*w*.62,.108,STEEL)
	beam(top-right*w*.44,top+Vector3.UP*.41,.061,IRON)
	beam(top+right*w*.44,top+Vector3.UP*.41,.061,IRON)
	Pennant.hang(site.body,top,yaw,w,h,n,Signet,"TexasRecon")


func stack_light(p: Vector3,yaw: float,count: int) -> void:
	var b := Basis(Vector3.UP,yaw)
	beam(p-b.x*.436*count,p+b.x*.436*count,.161,IRON)
	for j in count:
		var stem := p+b.x*(j-(count-1)*.5)*.872
		var c := stem+Vector3.UP*.547
		beam(stem,c,.156,OXIDE)
		k.place("steel",c,Vector3(.741,.67,.364),SOOT,b)
		k.place("beacon" if j%4!=2 else "round",c+b.z*.21,Vector3(.603,.489,.179),LAMP if j%4!=2 else INK,b)
		for i in 3:
			var q := c+b.z*.304+Vector3.UP*(i-1.)*.171
			k.place("steel",q,Vector3(.673,.038,.116),IRON,b*Basis(Vector3.RIGHT,.39))


func array(base: Vector3,h: float,lean: float) -> Vector3:
	var u := Vector3(lean,h,.075)
	var tip := base+u
	for j in 3:
		var a := Vector3(cos(j*TAU/3.),0,sin(j*TAU/3.))
		var b := a.rotated(Vector3.UP,-TAU/3.)
		var prev := base+a*.743
		beam(prev-Vector3.UP,tip,.112,STEEL)
		for n in 6:
			var height := n/6.
			var next := base.lerp(tip,height)+b*.743*(1.-height)
			var corner := base.lerp(tip,(n+1.)/6.)+a*.743*(1.-(n+1.)/6.)
			beam(prev,next,.086,MEDAL)
			beam(next,corner,.067,IRON)
			prev = corner
	var up := tip+Vector3.UP*2.478
	beam(tip-Vector3.UP*.316,up,.087,INK)
	for j in 5:
		var c := tip+Vector3.UP*(.287+j*.327)
		var r := Vector3(.641-.063*j,0.,.78-.072*j)
		beam(c-r,c+r,.064,MEDAL)
	k.place("beacon",up,Vector3(.173,.231,.178),RED)
	return tip


func fence(a: Vector2,b: Vector2,bays: int,h: float,cut := -1) -> void:
	var along := a.direction_to(b)
	var look := Basis(Vector3.UP,-atan2(along.y,along.x))
	var prev := Vector3.ZERO
	for j in bays+1:
		var q := a.lerp(b,float(j)/bays)
		var foot := at(q.x,q.y)
		var pole := foot+Vector3.UP*(h+rng.randf_range(-.15,.17))
		beam(foot-Vector3.UP*.412,pole,.177,IRON)
		site.part("flaking",foot+Vector3.UP*.337,Vector3(.752,.868,.762),MOSS,Basis.IDENTITY,true)
		var high := pole+look*Vector3(.04,.611,.371)
		beam(pole-Vector3.UP*.17,high,.129,OXIDE)
		if j>0 and cut!=j:
			var low := prev-Vector3.UP*h
			for level in [.11,.5,.896]:
				beam(prev-Vector3.UP*h*level,pole-Vector3.UP*h*level,.139,STEEL)
			var size := prev.distance_to(pole)
			var pieces := ceili(size/.644)
			for n in pieces:
				var t := (n+.5)/pieces
				var height := rng.randf_range(h*.68,h*1.05)
				var spot := low.lerp(foot,t)
				k.place("flaking",spot+Vector3.UP*(height*.387),
					Vector3(size/pieces+.058,height,.081),FLAKE[(j+n)%6],look*Basis(Vector3.BACK,.092*sin(n)))
			if j%4==2:
				beam(low,pole-Vector3.UP*.72,.11,OXIDE)
			coil(prev,pole,look.z)
			site.shape((low+foot)*.5+Vector3.UP*h*.371,Vector3(size,h*.798,.21),look)
		prev = pole


func coil(a: Vector3,b: Vector3,forward: Vector3) -> void:
	var segments := maxi(12,roundi(a.distance_to(b)*12.74))
	var last := a
	var phase := rng.randf_range(-.73,1.74)
	beam(a+forward*.186,b+forward*.188,.046,IRON)
	for j in segments:
		var t := (j+1.)/segments
		var angle := phase+j*.897
		var center := a.lerp(b,t)+Vector3.UP*(.147-.41*t*(1.-t))
		var radius := Vector3.UP*cos(angle)+forward*sin(angle)
		var p := center+radius*.381
		beam(last,p,.028,STEEL)
		if j%3==2:
			beam(p-radius*.109,p+radius*.097,.024,OXIDE)
		last = p


func light(p: Vector3,reach := 6.) -> void:
	var bulb := OmniLight3D.new()
	bulb.position = p
	bulb.light_color = Color("ffdda0")
	bulb.light_energy = 3.05
	bulb.omni_range = reach
	bulb.distance_fade_enabled = true
	bulb.distance_fade_begin = 42.
	bulb.distance_fade_length = 11.
	site.body.add_child(bulb)
