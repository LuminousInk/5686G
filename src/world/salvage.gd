extends RefCounted

# A burned shell with open window frames, pressed steel fenders and exposed hubs.
# Local -Z is forward. Geometry is shared by paint / damage variant.
const Stock = preload("res://world/model_stock.gd")
# Leave the signed taxi and a few torched shells in the mix. Imported wrecks
# inherit the same road-normal basis and broad-phase footprint.
const GARAGE := {1:44,2:41,3:46,4:39,5:44,7:41,8:46,10:39,11:44}
const RUBBER := Color(.126,.114,.105,.03)
const BURN := Color(.162,.123,.101,.17)
const CHROME := Color(.62,.62,.6,.42)
const BARE := Color(.34,.226,.157,.71)
const STOP := Color(.62,.084,.036,.26)
const IVORY := Color(.81,.76,.61,.41)
const GLASS := Color(.21,.28,.27,.09)
const COATS := ["b1771f","a5ad99","6f372a","58878c","cec1a5","8f3526"]
static var skins := {}
static var finish: ShaderMaterial
var st := SurfaceTool.new()
var rng := RandomNumberGenerator.new()
var coat: Color


static func material() -> ShaderMaterial:
	if not finish:
		finish = ShaderMaterial.new()
		finish.shader = preload("res://world/oxidation.gdshader")
		finish.set_shader_parameter("corrosion",preload("res://rendering/materials/iron_color.png"))
		finish.set_shader_parameter("scars",preload("res://rendering/materials/iron_normal.png"))
		finish.set_shader_parameter("wear",preload("res://world/materials/wash.png"))
	return finish


func face(a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color) -> void:
	var n := (c-a).cross(b-a).normalized()
	st.set_normal(n)
	st.set_color(color)
	for p: Vector3 in [a,b,c,c,b,d]:
		st.add_vertex(p)


func beam(p: Vector3,q: Vector3,w: float,h: float,tint: Color) -> void:
	var axis := p.direction_to(q)
	var side := axis.cross(Vector3.RIGHT if absf(axis.y)>.95 else Vector3.UP).normalized()*w*.5
	var up := side.cross(axis).normalized()*h*.5
	face(p+side+up,p+side-up,q+side+up,q+side-up,tint)
	face(p-side-up,p-side+up,q-side-up,q-side+up,tint)
	face(p-side+up,p+side+up,q-side+up,q+side+up,tint)
	face(q-side-up,q+side-up,p-side-up,p+side-up,tint)
	face(p-side-up,p+side-up,p-side+up,p+side+up,tint)
	face(q-side+up,q+side+up,q-side-up,q+side-up,tint)


func wheel(hub: Vector3,axis: Vector3,r: float,t: float,tone: Color,rim := 0.) -> void:
	var u := axis.cross(Vector3.UP).normalized()
	var v := axis.cross(u)
	for i in 18:
		var a := i*TAU/18.
		var b := a+TAU/18.
		var p := u*cos(a)+v*sin(a)
		var q := u*cos(b)+v*sin(b)
		var end := hub+axis*t
		face(hub+p*r,hub+q*r,end+p*r,end+q*r,tone)
		face(end+p*r,end+q*r,end+p*rim,end+q*rim,tone)
		if rim>0.:
			face(hub+q*rim,hub+p*rim,end+q*rim,end+p*rim,tone)


func flank(side: float) -> void:
	var right := Vector3.RIGHT*side
	var u := Vector3.UP
	for z in [-1.48,1.51]:
		var center := right*.77+Vector3(0,.31,z)
		var stripped := rng.randf()<.28
		if not stripped:
			wheel(center,right,.368,.241,RUBBER,.207)
		wheel(center+right*.07,right,.213,.18,BARE,.158)
		wheel(center+right*.075,right,.158,.119,BURN)
		wheel(center+right*.12,right,.085,.14,CHROME)
		for i in 5:
			wheel(center+right*.173+Vector3.UP.rotated(right,i*TAU/5.)*.121,right,.017,.045,CHROME)
		for i in 9:
			var a := PI*i/9.
			var p := Vector3(0,sin(a),cos(a))
			var q := Vector3(0,sin(a+PI/9.),cos(a+PI/9.))
			var c := center+right*.25
			face(c+p*.408,c+q*.408,c+p*.47,c+q*.47,coat)
			face(c+p*.47,c+q*.47,c+p*.47-right*.24,c+q*.47-right*.24,BARE)
	# Curved door skins and waistline. Gaps expose the dark interior.
	for zone: Vector2 in [Vector2(-2.52,-1.92),Vector2(-1.04,.12),Vector2(.14,1.07),Vector2(1.96,2.47)]:
		var a := Vector3(0,0,zone.x)
		var b := Vector3(0,0,zone.y)
		var p := right*.93+u*.29
		var q := right*1.002+u*.62
		var r := right*.972+u*.88
		face(a+p,b+p,a+q,b+q,coat)
		face(a+q,b+q,a+r,b+r,coat)
		beam(a+p,b+p,.04,.065,BARE)
		if absf(zone.x)<1.25:
			var grip := b+right*1.013+u*.773
			beam(grip-Vector3.BACK*.23,grip-Vector3.BACK*.05,.034,.043,CHROME)
	for z in [-1.48,1.51]:
		var p := Vector3(0,.79,z)+right*.999
		beam(p-Vector3.BACK*.55,p+Vector3.BACK*.55,.129,.182,coat)
	beam(Vector3(0,.863,-2.48)+right*.967,Vector3(0,.874,2.49)+right*.967,.05,.04,CHROME)
	var top := right*.728+u*1.448
	var edge := right*.931+u*.902
	beam(edge-Vector3.BACK*1.26,top-Vector3.BACK*.58,.073,.083,coat)
	beam(top+Vector3.BACK*.845,edge+Vector3.BACK*1.46,.153,.129,coat)
	beam(top+Vector3.BACK*.17,edge+Vector3.BACK*.15,.067,.092,BARE)
	beam(top-Vector3.BACK*.60,top+Vector3.BACK*.91,.075,.07,CHROME)
	beam(edge+Vector3.BACK*1.37,edge+Vector3.BACK*2.45+u*.169,.116,.156,coat)
	var taillight := Vector3(0,.834,2.493)+right*.82
	wheel(taillight,Vector3.BACK,.135,.098,CHROME)
	wheel(taillight+Vector3.BACK*.092,Vector3.BACK,.104,.025,STOP)
	for x in [.58,.817]:
		var lamp: Vector3 = right*x+Vector3(0,.695,-2.46)
		wheel(lamp,Vector3.FORWARD,.113,.073,CHROME)
		wheel(lamp+Vector3.FORWARD*.069,Vector3.FORWARD,.082,.017,BURN)


# The shell has been stripped for parts. What survives of the roof,
# windscreen, backlight and chrome trim differs between the six paint jobs.
func details(id: int) -> void:
	var taxi := id==0
	for side: float in [-1.,1.]:
		var x := side*.96
		var door := Vector3(x,.89,-.78)
		beam(door,door+Vector3(side*.253,.147,-.078),.047,.037,BARE)
		if taxi or rng.randf()>.4:
			var p := door+Vector3(side*.21,.147,-.078)
			beam(p,p+Vector3(side*.159,.044,.018),.054,.12,CHROME)
		# Falling roof pillars and shards left inside the rubber seal.
		var edge := Vector3(x*.97,.932,1.403)
		var post := Vector3(side*.715,1.443,.852)
		face(edge,post,edge-Vector3.BACK*.229,post-Vector3.BACK*.139,coat)
		for j in 4:
			var p := edge.lerp(post,j*.22)
			var q := edge.lerp(post,(j+1)*.22)
			var cut := Vector3.RIGHT*side*rng.randf_range(.102,.254)
			face(p,q,p-cut,q-cut*.48,GLASS)
		# Narrow chrome mouldings follow the belt line and rear panel crease.
		beam(Vector3(x,.821,2.476),Vector3(x,.901,1.382),.041,.035,CHROME)
		beam(Vector3(side*.101,.91,2.3),Vector3(side*.61,.954,1.4),.016,.017,BARE)
		if not taxi:
			continue
		var stripe := Vector3(side*1.007,.657,-1.03)
		for j in 23:
			var base := stripe+Vector3.BACK*(.087*j)
			for k in 2:
				var p := base+Vector3(-side*.009*k,k*.083,0)
				beam(p,p+Vector3.BACK*.085,.016,.083,BURN if (j+k)%2 else IVORY)
	beam(Vector3(-.72,1.433,.89),Vector3(.72,1.433,.89),.081,.064,BARE)
	beam(Vector3(-.93,.92,1.45),Vector3(.93,.92,1.45),.04,.033,CHROME)
	if taxi:
		# An exposed light box and broken antenna identify the airport cab.
		beam(Vector3(-.364,1.527,-.19),Vector3(.32,1.551,-.19),.302,.092,BURN)
		beam(Vector3(-.27,1.64,-.19),Vector3(.246,1.66,-.19),.173,.19,IVORY)
		var mast := Vector3(-.734,.924,1.938)
		beam(mast,mast+Vector3(.07,.55,-.131),.029,.025,BARE)
		beam(mast+Vector3(.07,.55,-.131),mast+Vector3(.157,.788,-.061),.016,.019,CHROME)


func stamp(parent: Node3D,p: Vector3,words: String,pixels: float) -> void:
	var plate := Label3D.new()
	plate.position = p
	plate.text = words
	plate.pixel_size = pixels
	plate.font_size = 52
	plate.outline_size = 1
	plate.modulate = Color("2d2018")
	plate.visibility_range_end = 32.
	parent.add_child(plate)


func model(id: int) -> Mesh:
	if skins.has(id):
		return skins[id]
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed = 63110+id
	coat = Color(COATS[id%COATS.size()])
	coat.a = .93
	beam(Vector3(0,.287,-2.46),Vector3(0,.287,2.44),1.54,.286,BURN)
	beam(Vector3(0,.88,-2.49),Vector3(0,.91,-1.27),1.96,.13,coat)
	beam(Vector3(0,.91,1.39),Vector3(0,.876,2.478),1.92,.075,coat)
	for side in [-1.,1.]:
		flank(side)
		var p := Vector3(0,.55,2.442*side)
		beam(p-Vector3.RIGHT*.963,p+Vector3.RIGHT*.963,.157,.51,coat if side>0 else BURN)
		var b := Vector3(0,.39,2.553*side)
		beam(b-Vector3.RIGHT*1.06,b+Vector3(1.055,rng.randf_range(-.184,.03),.04),.16,.143,CHROME)
		var seat := Vector3(side*.411,.51,.27)
		beam(seat-Vector3.BACK*.64,seat,.735,.139,BURN)
		beam(seat,seat+Vector3(0,.535,.12),.65,.148,BURN)
	for j in 4:
		var p := Vector3(0,.54+j*.065,-2.531)
		beam(p-Vector3.RIGHT*.461,p+Vector3.RIGHT*.461,.036,.026,CHROME)
	beam(Vector3(-.8,.812,-.956),Vector3(.8,.812,-.956),.43,.218,BURN)
	wheel(Vector3(-.48,.935,-.675),Vector3(0,.5,.866),.183,.039,BARE,.155)
	beam(Vector3(-.76,.645,2.54),Vector3(.76,.645,2.54),.045,.041,CHROME)
	for j in 3:
		var p := Vector3(-.18+j*.145,.75,2.54)
		beam(p,p+Vector3(.116,.009,0),.028,.053,BARE)
	beam(Vector3(-.188,.56,2.546),Vector3(.188,.56,2.546),.026,.184,CHROME)
	details(id)
	if id%3!=2:
		for i in range(-3,3):
			var a := Vector3(i*.25,1.51-i*i*.0065,-.593)
			var b := Vector3((i+1)*.25,1.51-(i+1)*(i+1)*.0065,-.593)
			var bow := Vector3(0,-.043,1.51)
			face(a,b,a+bow,b+bow,coat)
	st.index()
	var mesh := st.commit()
	mesh.surface_set_material(0,material())
	skins[id] = mesh
	return mesh


func add(parent: Node3D,at: Vector3,direction: Vector3,id: int,up := Vector3.UP) -> void:
	var body := StaticBody3D.new()
	body.name = "SalvagedSedan"
	parent.add_child(body)
	body.transform = Transform3D(Basis.looking_at(direction,up),at)
	var slot: int = GARAGE.get(id,-1)
	var dim := Stock.dimensions(slot)
	var turn := PI*.5 if dim.x>dim.z else 0.
	if Stock.place(body,slot,Vector3.DOWN*.053,turn,0.,320.):
		var width := clampf(minf(dim.x,dim.z),1.68,2.03)
		var height := clampf(dim.y*.74,.7,1.2)
		hull(body,Vector3(width,height,4.76))
		return
	var visual := MeshInstance3D.new()
	visual.mesh = model(id)
	visual.visibility_range_end = 320.
	body.add_child(visual)
	stamp(body,Vector3(0,.553,2.569),"TX %03d"%posmod(roundi(at.x*11+at.z*13),1000),.0018)
	if id==0:
		stamp(body,Vector3(0,1.651,-.094),"TAXI",.0033)
	hull(body,Vector3(1.94,.87,5.02))


func hull(body: StaticBody3D,size: Vector3) -> void:
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.position.y = size.y*.5+.055
	collision.shape = shape
	body.add_child(collision)
