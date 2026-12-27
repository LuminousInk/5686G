extends Node3D

# A level mounting ring and a separate tracking head keep the roof hardware
# seated when the gunner elevates its sight. Sockets, aim, ammo, cooldown and
# damage are owned by the existing vehicle systems.
const Stock = preload("res://world/model_stock.gd")
const Kit = preload("res://world/civic.gd")
const Trim = preload("res://vehicles/coachwork.gd")
const BODY := "384849"
const EDGE := "8e694c"
const IRON := "48433e"
const DARK := "252728"
const PAINT := "8c482d"
const BOLT := "c29d6a"
const FORWARD := Basis(Vector3.RIGHT,PI*.5)
const AXLE := Basis(Vector3.BACK,PI*.5)
var platform := Kit.new()
var head := Kit.new()
var gimbal := Node3D.new()
var muzzles := PackedVector3Array()
var active := 0


static func install(socket: Node3D,id: String) -> bool:
	if not Stock.available(46):
		return false
	var mount := new()
	mount.name = "LocalMount"
	mount.gimbal.name = "TrackingHead"
	mount.add_child(mount.gimbal)
	if not mount.build(id):
		mount.free()
		return false
	Trim.publish(mount.platform,mount)
	Trim.publish(mount.head,mount.gimbal)
	mount.platform = null
	mount.head = null
	socket.add_child(mount)
	mount.align(socket.basis,socket.basis)
	return true


func align(parent: Basis,aim: Basis) -> void:
	basis = parent.transposed()
	gimbal.basis = aim


func muzzle() -> Vector3:
	var point := gimbal.to_global(muzzles[active])
	active = (active+1)%muzzles.size()
	return point


func build(id: String) -> bool:
	match id:
		"heavy_mg":
			turntable(.382)
			if not fit_model(0,Vector3(.0666,-.2664,.332),PI,1.48):
				return false
			head.place("steel",Vector3(0.,-.129,.095),Vector3(.25,.101,.33),BODY)
			for side: float in [-1.,1.]:
				head.place("drum",Vector3(side*.161,-.035,0.),Vector3(.143,.103,.143),EDGE,AXLE)
				head.place("steel",Vector3(side*.136,-.084,.014),Vector3(.029,.162,.22),IRON)
			muzzles.append(Vector3(0.,0.,1.074))
		"auto_turret":
			turntable(.329)
			if not turret():
				return false
			head.place("drum",Vector3(0.,-.218,0.),Vector3(.336,.099,.336),DARK)
			head.place("round",Vector3(0.,-.228,0.),Vector3(.335,.161,.335),BODY)
			muzzles.append(Vector3(0.,0.,.887))
		"rocket_pod":
			turntable(.353)
			pod()
		"twin_smg":
			deck()
			for side: float in [-1.,1.]:
				if not fit_model(6,Vector3(.297*side,-.268,.131),0.,.513):
					return false
				muzzles.append(Vector3(.297*side,0.,.389))
				head.place("steel",Vector3(.298*side,-.159,.07),Vector3(.118,.103,.152),BODY)
				head.place("steel",Vector3(.29*side,-.11,.007),Vector3(.028,.073,.29),EDGE)
		"harpoon":
			deck()
			winch()
		"spiked_ram":
			ram()
		"welded_plate":
			sides()
		_:
			return false
	return true


func fit_model(slot: int,where: Vector3,yaw: float,length: float) -> bool:
	var piece := Stock.place(gimbal,slot,where,yaw,length,121.)
	if not piece:
		return false
	piece.remove_from_group(&"field_model")
	return true


# The blue turret is supplied on a tripod. Reuse its upper assembly above
# the bearing seam, leaving its complete original mesh on the ground units.
func turret() -> bool:
	var fixture := Node3D.new()
	var source := Stock.place(fixture,78,Vector3.ZERO,0.,1.)
	var mounted := false
	if source:
		var parts := source.find_children("*","MeshInstance3D",true,false)
		if parts.size()==1:
			mounted = head_from(parts[0])
	fixture.free()
	return mounted


func head_from(source: MeshInstance3D) -> bool:
	if not source.mesh or source.mesh.get_surface_count()!=1:
		return false
	var native := source.transform
	var host := source.get_parent()
	while host:
		if host is Node3D:
			native = host.transform*native
		host = host.get_parent()
	var data := source.mesh.surface_get_arrays(0)
	if not data[Mesh.ARRAY_INDEX] or not data[Mesh.ARRAY_NORMAL] or not data[Mesh.ARRAY_TEX_UV]:
		return false
	var vertices: PackedVector3Array = native*data[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var detail := PackedInt32Array()
	for i in range(0,ids.size(),3):
		var a := ids[i]
		var b := ids[i+1]
		var c := ids[i+2]
		if maxf(vertices[a].y,maxf(vertices[b].y,vertices[c].y))>.56236:
			detail.append(a)
			detail.append(b)
			detail.append(c)
	if detail.size()<900 or detail.size()==ids.size():
		return false
	var mesh := preload("res://vehicles/salvage_car.gd").section(data,detail,source.get_active_material(0))
	var origin := Vector3(0.,.709,-.1544)
	mesh.transform = Transform3D(Basis.from_scale(Vector3.ONE*1.69),-origin*1.69)*native
	gimbal.add_child(mesh)
	return true


func turntable(height: float) -> void:
	gimbal.position.y = height
	for row: Array in [[.003,.835,.098,DARK],[.057,.659,.065,BODY],[.098,.612,.025,EDGE],
			[.135,.465,.067,IRON],[.214,.329,.137,BODY]]:
		platform.place("drum",Vector3.UP*float(row[0]),Vector3(row[1],row[2],row[1]),row[3])
	for i in 12:
		var p := Vector3(.364,.066,0.).rotated(Vector3.UP,TAU*i/12.)
		platform.place("drum",p,Vector3(.028,.032,.028),BOLT)
	for side: float in [-1.,1.]:
		Trim.bar(platform,Vector3(side*.48,-.361,.013),Vector3(side*.306,.011,.013),.049,IRON)
		platform.place("steel",Vector3(side*.474,-.324,.0),Vector3(.115,.104,.42),EDGE)


func deck() -> void:
	gimbal.position.y = .213
	platform.place("steel",Vector3(0.,-.073,0.),Vector3(.931,.135,.312),BODY)
	platform.place("drum",Vector3(0.,.036,0.),Vector3(.309,.148,.309),DARK)
	head.place("steel",Vector3(0.,-.172,.0),Vector3(.815,.083,.131),IRON)
	for i in 7:
		platform.place("drum",Vector3((i-3)*.137,-.038,.156),Vector3(.041,.034,.041),EDGE,FORWARD)


func pod() -> void:
	for i in 4:
		var x := (i-1.5)*.229
		var p := Vector3(x,0.,.166)
		head.place("drum",p,Vector3(.225,1.01,.225),BODY,FORWARD)
		for level: float in [-.317,.451,.629]:
			head.place("drum",Vector3(x,0.,level),Vector3(.231,.055,.231),EDGE,FORWARD)
		head.place("drum",Vector3(x,0.,.669),Vector3(.191,.012,.191),DARK,FORWARD)
		head.place("round",Vector3(x,0.,.664),Vector3(.128,.128,.188),PAINT)
		muzzles.append(Vector3(x,0.,.758))
	for z: float in [-.227,.261]:
		for side: float in [-1.,1.]:
			head.place("steel",Vector3(0.,side*.112,z),Vector3(.956,.038,.087),IRON)
		head.place("steel",Vector3(0.,.141,z),Vector3(.474,.014,.051),BOLT)
	head.place("steel",Vector3(0.,-.139,0.),Vector3(.412,.12,.528),DARK)


func winch() -> void:
	head.place("drum",Vector3(0.,0.,.19),Vector3(.148,.934,.148),IRON,FORWARD)
	head.place("drum",Vector3(0.,0.,.783),Vector3(.055,.286,.055),EDGE,FORWARD)
	head.place("steel",Vector3(0.,-.127,.024),Vector3(.129,.21,.361),DARK)
	head.place("steel",Vector3(0.,.06,.819),Vector3(.017,.109,.185),BODY,Basis(Vector3.RIGHT,.48))
	for z: float in [-.214,.179,.479,.601]:
		head.place("drum",Vector3(0.,0.,z),Vector3(.181,.055,.181),PAINT,FORWARD)
	for side: float in [-1.,1.]:
		head.place("steel",Vector3(.083*side,0.,.818),Vector3(.189,.027,.043),BODY,
			Basis(Vector3.UP,side*.649))
		head.place("drum",Vector3(side*.284,-.078,-.016),Vector3(.177,.14,.177),EDGE,AXLE)
		for i in 6:
			head.place("drum",Vector3(side*(.226+.026*i),-.078,-.016),
				Vector3(.241 if i in [0,5] else .195,.017,.241 if i in [0,5] else .195),IRON,AXLE)
		Trim.bar(head,Vector3(side*.249,-.013,-.018),Vector3(side*.108,.01,.487),.009,DARK)
	muzzles.append(Vector3(0.,0.,.933))


func ram() -> void:
	for side: float in [-1.,1.]:
		var turning := Basis(Vector3.UP,.27*side)
		platform.place("steel",Vector3(.502*side,.011,.174),Vector3(1.053,.328,.07),PAINT,turning)
		for y: float in [-.147,.162]:
			platform.place("steel",Vector3(.49*side,y,.191),Vector3(1.075,.034,.093),IRON,turning)
		Trim.bar(platform,Vector3(.522*side,-.047,-.249),Vector3(.516*side,-.027,.174),.047,DARK)
		for i in 4:
			var at := Vector3((i+.54)*.242*side,.048,.332-.066*i)
			platform.place("steel",at,Vector3(.112,.12,.078),DARK,turning)
			platform.place("drum",at+Vector3.BACK*.054,Vector3(.085,.122,.085),EDGE,FORWARD)
			for flip: float in [-1.,1.]:
				platform.place("steel",at+Vector3(0.,flip*.029,.172),
					Vector3(.033,.022,.163),IRON,Basis(Vector3.RIGHT,flip*.346))


func sides() -> void:
	for side: float in [-1.,1.]:
		for i in 4:
			var origin := Vector3(.925*side,.084,.554-i*.379)
			platform.place("steel",origin,Vector3(.072,.509,.354),BODY if i%2==0 else IRON,
				Basis(Vector3.BACK,side*.09))
			platform.place("steel",origin+Vector3(.044*side,-.123,0.),Vector3(.019,.064,.349),PAINT)
			for y: float in [-.192,.194]:
				for end: float in [-1.,1.]:
					var pos := origin+Vector3((.036-y*.09)*side,y,end*.127)
					platform.place("drum",pos,Vector3(.031,.023,.031),EDGE,AXLE)
		for i in 3:
			platform.place("steel",Vector3(side*(.881-i*.029),.414+i*.099,-.135),
				Vector3(.041,.052,1.36-i*.095),IRON,Basis(Vector3.BACK,side*.1))
		Trim.bar(platform,Vector3(side*.96,.319,.602),Vector3(side*.768,.75,.147),.032,EDGE)
		Trim.bar(platform,Vector3(side*.96,.319,-.87),Vector3(side*.782,.751,-.717),.032,EDGE)
