extends "res://world/towns/fittings.gd"

const Order = preload("res://world/cities/river_standard.gd")
const Sail = preload("res://world/population/relief_canvas.gd")
const Cast = preload("res://world/population/cast.gd")
const Stock = preload("res://world/model_stock.gd")
const TABARD := "80252b"
const COAL := "332827"
const LINEN := "cbba90"
const OAK := "654032"
const MOSS := "515846"
const BLOOD := "9b3934"
const OXIDE := "813e2b"
const QUARRY := ["b89b73","977b59","9e795c","bd966e","d4b991","735b4c","9c815f"]
const SCRAP := ["835742","564842","5f3c2e","8c7466","694f43","77533f"]
var site
var bags := preload("res://world/population/revetment.gd").new()


func begin(yard,seed_value: int) -> void:
	site = yard
	start(site.art,Vector3.ONE)
	rng.seed = seed_value


func end() -> void:
	bags.finish(site.body)
	k = null
	site = null


func at(x: float,z: float,h := 0.) -> Vector3:
	var p: Vector3 = site.at(x,z)
	return p+Vector3.UP*h


func fabric(top: Vector3,yaw: float,width: float,height: float,n: int) -> void:
	var r := Vector3.RIGHT.rotated(Vector3.UP,yaw)*width
	beam(top-r*.573,top+r*.573,.088 if width<2.7 else .126,COAL)
	beam(top-r*.44,top+Vector3.UP*.461,.042,RUST)
	beam(top+r*.44,top+Vector3.UP*.461,.042,RUST)
	for i in 7:
		var c := top+r*(i/6.-.5)
		k.place("patinated",c,Vector3(.12,.18,.12),GOLD)
	Order.hang(site.body,top,yaw,width,height,n)


func lamp_cage(p: Vector3,yaw := 0.,radius := .23) -> void:
	var b := Basis(Vector3.UP,yaw).scaled_local(Vector3.ONE*radius)
	k.place("lamp",p,Vector3(1.44,2.44,1.44),LAMP,b)
	for side: int in [-1,1]:
		var q := p+b.y*1.37*side
		k.place("steel",q,Vector3(2.1,.36,2.1),COAL,b)
		beam(q-b.x*.891+b.z*.87,q+b.x*.891-b.z*.87,.037,COAL)
	for i in 4:
		var a := p+b.x*(1 if i%2 else -1)*.839+b.z*(1 if i<2 else -1)*.839
		beam(a-b.y*1.39,a+b.y*1.39,.034,IRON)
	k.place("calotte",p+b.y*1.47,Vector3(2.16,1.9,2.16),RUST,b)


func crossing(p: Vector3,yaw: float,h: float,paint := LINEN) -> void:
	var b := Basis(Vector3.UP,yaw)
	k.place("timber",p,Vector3(h*.174,h,h*.087),paint,b)
	k.place("timber",p+Vector3.UP*.131*h,Vector3(.74*h,.167*h,h*.096),paint,b)


func wreckage(x: float,z: float,r: float,count: int,plaster := true) -> void:
	site.dust.gather(site,x,z,r*1.08,4*count)
	for i in count:
		var offset := Vector2.from_angle(rng.randf()*TAU)*r*sqrt(rng.randf())
		var p := at(x+offset.x,z+offset.y)
		var scale := rng.randf_range(.091,.957)*lerpf(1.,.46,offset.length()/r)
		var b := Basis.from_euler(Vector3(rng.randfn(0,.35),rng.randf()*TAU,rng.randfn(0,.34)))
		if i%4==1 or not plaster and i%3==2:
			k.place("timber",p+Vector3.UP*.026,Vector3(2.89,.214,.427)*scale,SCRAP[i%6],b)
		elif i%6==3:
			k.place("flaking",p,Vector3(.85,.53,.72)*scale,QUARRY[i%7],b)
		else:
			var tone: String = QUARRY[i%7] if plaster else SCRAP[i%6]
			k.place("scree"+str(i%6),p,Vector3(1.04,.741,.91)*scale,tone,b)


func stretcher(p: Vector3,yaw: float,blanket: String,packed := false) -> void:
	var b := Basis(Vector3.UP,yaw)
	for end_z: float in [-.76,.76]:
		for side: int in [-1,1]:
			var foot := p+b*Vector3(.376*side,-.047,end_z)
			beam(foot,p+b*Vector3(-.377*side,.547,end_z),.044,STEEL)
	for side: int in [-1,1]:
		var edge := p+b*Vector3(.412*side,.562,0)
		beam(edge-b.z*1.349,edge+b.z*1.349,.047,IRON)
		for j: int in [-1,1]:
			beam(edge+b.z*1.139*j,edge+b.z*1.351*j,.061,OAK,"timber")
	k.place("timber",p+b.y*.554,Vector3(.814,.091,2.139),LINEN,b)
	k.place("round",p+b*Vector3(.01,.671,-.768),Vector3(.716,.213,.454),BONE,b)
	var cover := p+b*Vector3(.0,.623,.39)
	k.place("timber",cover,Vector3(.84,.116,1.25),blanket,b)
	for i in 5:
		var off := b*Vector3(.0,.063,.15*i-.29)
		k.place("round",cover+off,Vector3(.853,.093,.41),blanket,b)
	if packed:
		k.place("patinated",cover+b*Vector3(.0,.233,.382),Vector3(.328,.826,.328),OAK,b*Basis(Vector3.BACK,PI*.5))
		for j in [-1,1]:
			k.place("patinated",cover+b*Vector3(.212*j,.233,.382),Vector3(.342,.065,.342),COAL,b*Basis(Vector3.BACK,PI*.5))
	else:
		var a := p+b*Vector3(-.632,1.97,-.939)
		beam(a-Vector3.UP*2.,a,.03,STEEL)
		beam(a-b.x*.14,a+b.x*.239,.024,STEEL)
		k.place("round",a+b*Vector3(.14,-.223,0),Vector3(.194,.426,.129),LINEN,b)
		wire(a+b*Vector3(.14,-.398,0),p+b*Vector3(-.285,.68,-.37),.31,.017)


func canisters(x: float,z: float,yaw: float,count: int) -> void:
	var b := Basis(Vector3.UP,yaw)
	for i in count:
		var d := b*Vector3((i-(count-1)*.5)*.561,0,.08*cos(i*2.33))
		var p := at(x+d.x,z+d.z)
		var paint := TABARD if i%3 else MOSS
		k.place("patinated",p+Vector3.UP*.714,Vector3(.445,1.57,.445),paint)
		k.place("round",p+Vector3.UP*1.431,Vector3(.449,.47,.449),paint)
		for j in 3:
			k.place("patinated",p+Vector3.UP*(.14+.59*j),Vector3(.466,.091,.466),IRON if j<2 else LINEN)
		beam(p+Vector3.UP*1.586,p+Vector3.UP*1.794,.076,STEEL)
		k.place("patinated",p+Vector3.UP*1.791,Vector3(.23,.041,.23),GOLD)
		if i:
			wire(at(x,z,1.01),p+Vector3.UP*1.66,.933,.052)
	site.shape(at(x,z,.74),Vector3(count*.561,1.48,.596),b)


func canvas(a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: String,key: int,tension: float) -> void:
	var points := [a,b,c,d]
	for i in 4:
		var q: Vector3 = points[i]
		var r: Vector3 = points[(i+1)%4]
		wire(q,r,tension*(.7 if i%2 else .46),.041)
		beam(q-Vector3.UP*.113,q+Vector3.UP*.137,.168,LINEN)
	Sail.stretch(site.body,a,b,c,d,color,key,tension)
