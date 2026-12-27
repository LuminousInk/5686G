extends RefCounted

# All three crops use real leaves. Each leaf has a spine, a drooping tip and
# its own direction, so the rows read in profile as well as from the air.
const Batch = preload("res://world/static_batch.gd")
static var models := {}
static var surface: ShaderMaterial
var tool := SurfaceTool.new()
var rng := RandomNumberGenerator.new()


func triangle(a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	var normal := (c-a).cross(b-a)
	if normal.length_squared()<.00000000001:
		return
	tool.set_normal(normal.normalized())
	tool.set_color(tint)
	tool.add_vertex(a)
	tool.add_vertex(b)
	tool.add_vertex(c)


func fin(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color) -> void:
	triangle(a,b,c,tint)
	triangle(c,d,a,tint.darkened(.058))


func stem(a: Vector3,b: Vector3,base: float,end: float,color: Color) -> void:
	var axis := a.direction_to(b)
	var right := axis.cross(Vector3.BACK).normalized()
	for i in 5:
		var u := right.rotated(axis,TAU*i/5.)
		var v := right.rotated(axis,TAU*(i+1)/5.)
		fin(a+u*base,b+u*end,b+v*end,a+v*base,color)


func blade(p: Vector3,phase: float,length: float,tint: Color,broad: bool) -> void:
	var forward := Vector3.RIGHT.rotated(Vector3.UP,phase)
	var right := forward.cross(Vector3.UP)
	var low := p
	var wide := right*.008
	for i in range(1,6):
		var f := i*.2
		var delta := length*(.425*sin(f*2.9)-f*f*.17)
		var q := p+forward*f*length+Vector3.UP*delta
		var radius := sin(PI*f)*length*(.275 if broad else .074)
		var edge := right*radius+Vector3.UP*(sin(f*3.+phase)*radius*.47)
		var tip := q+Vector3.UP*radius*.31
		fin(low-wide,low,tip,q-edge,tint)
		fin(low,low+wide,q+edge,tip,tint.lightened(.074))
		low = tip
		wide = edge


func maize(variant: int) -> void:
	var h := 1.54+variant*.21
	stem(Vector3.DOWN*.13,Vector3.UP*h,.028,.012,Color("7d7833"))
	for i in 10:
		var p := Vector3.UP*(.125+h*i*.078)
		var hue := Color("ad8844") if i<3 or variant==2 else Color("65703a")
		blade(p,i*2.4+.3*variant,rng.randf_range(.38,.79),hue.darkened(.11*i/10.),false)
	var ear := Vector3(.066,h*.53,.012)
	stem(ear-Vector3.UP*.06,ear+Vector3(.054,.24,.04),.054,.037,Color("bc8829"))
	for j in 7:
		var tip := Vector3.RIGHT.rotated(Vector3.UP,j*2.71)*rng.randf_range(.031,.165)
		var stalk := Vector3.UP*(h-.09)
		stem(stalk,stalk+tip+Vector3.UP*rng.randf_range(.145,.301),.009,.002,Color("deb16b"))


func sunflower(variant: int) -> void:
	var h := 1.4+variant*.18
	var hub := Vector3(.013,h,.16)
	var top := Vector3(0,h-.223,.04)
	stem(Vector3.DOWN*.12,top,.027,.016,Color("687138"))
	stem(top,hub,.019,.013,Color("767839"))
	for i in 7:
		blade(Vector3.UP*(.21+i*h*.106),i*2.39,rng.randf_range(.23,.43),Color("59622a"),true)
	var normal := Vector3(.18*variant,.17-.24*variant,1.).normalized()
	var a := normal.cross(Vector3.UP).normalized()
	var b := a.cross(normal)
	for i in 24:
		var angle := TAU*i/24.
		var n := a*cos(angle)+b*sin(angle)
		var u := a*cos(angle+.273)+b*sin(angle+.273)
		triangle(hub+normal*.036,hub+n*.095,hub+u*.095,Color("4c2711") if i%2 else Color("663716"))
		var leaf := Color("e7a01b") if i%3 else Color("ba6023")
		var tip := hub+n*rng.randf_range(.139,.195)-normal*(i%5)*.008
		var flare := hub+n*.136
		var w := n.cross(normal)*.023
		fin(hub+n*.08,flare-w,tip,flare+w,leaf)


func pad(p: Vector3,direction: Vector3,phase: float,size: float,grow: bool) -> Vector3:
	var normal := Vector3.RIGHT.rotated(Vector3.UP,phase)
	var wide := direction.cross(normal).normalized()*size*.57
	var core := p+direction*size
	for j in 12:
		var a := TAU*j/12.
		var b := TAU*(j+1)/12.
		var lo := core+direction*cos(a)*size+wide*sin(a)
		var hi := core+direction*cos(b)*size+wide*sin(b)
		triangle(core+normal*.041,lo,hi,Color("737c42"))
		triangle(core-normal*.042,hi,lo,Color("475a38"))
		if grow and j%3==0:
			stem(lo,lo+(lo-core).normalized()*.039,.005,.001,Color("cbb685"))
	var tip := p+direction*2.*size
	if grow:
		stem(tip-direction*.012,tip+direction*.061,.029,.019,Color("b22938"))
	return tip


func nopal(variant: int) -> void:
	for i in 5+variant:
		var arm := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var axis := (arm*.69+Vector3.UP).normalized()
		var tip := pad(Vector3.DOWN*.06,axis,i*2.4+.57,.19,false)
		var joint := pad(tip,Vector3.UP.rotated(arm,.25),i*.31,.153,true)
		for j in [-1.,1.]:
			pad(joint,(Vector3.UP+arm*j).normalized(),i-.73,.114,true)


func mesh(crop: String,variant: int) -> ArrayMesh:
	var code := "%s_%s"%[crop,variant]
	if models.has(code):
		return models[code]
	rng.seed = code.hash()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	match crop:
		"maize": maize(variant)
		"flower": sunflower(variant)
		"nopal": nopal(variant)
	var result := tool.commit()
	models[code] = result
	return result


func cultivate(lot,id: String) -> void:
	if not surface:
		surface = ShaderMaterial.new()
		surface.shader = preload("res://world/rangers/leaves.gdshader")
	var groups := {}
	var scatter := RandomNumberGenerator.new()
	scatter.seed = id.hash()
	for i in range(-6,7):
		var x := 14.35+1.25*i
		var crop := "maize" if id=="creedmoor" else "nopal"
		if i==-6 or i==6 or (id=="brushy_wells" and i%4==1):
			crop = "flower"
		var spacing := .69 if crop=="maize" else 1.24
		for j in floori(32./spacing):
			var z := -15.+spacing*j
			if absf(z-3.)<1.04 or absf(z+7.)<.64 or scatter.randf()<.083:
				continue
			var variant := scatter.randi_range(0,2)
			var key := crop+str(variant)
			if not groups.has(key):
				var batch := Batch.new()
				batch.template = mesh(crop,variant)
				groups[key] = batch
			var p: Vector3 = lot.at(x+scatter.randf_range(-.08,.08),z+scatter.randf_range(-.17,.17))
			var yaw := scatter.randf_range(-.63,.81) if crop=="flower" else scatter.randf()*TAU
			var k := scatter.randf_range(.796,1.106)
			var pose := Transform3D(Basis(Vector3.UP,yaw).scaled_local(Vector3.ONE*k),p)
			groups[key].add(pose,Color(1.,scatter.randf_range(.81,1.),.8))
	for key: String in groups:
		groups[key].publish(lot.body,"Crop_"+key,surface,245.)
