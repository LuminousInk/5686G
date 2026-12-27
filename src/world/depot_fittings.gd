extends RefCounted

# Replace the demonstration surfaces without moving their collision or
# changing the supply locker's inventory key. All distances are in metres.
const Stock = preload("res://world/model_stock.gd")
const Kit = preload("res://world/civic.gd")
const PAINT := "315655"
const LATCH := "a4733d"
const PIPE := "47423b"
const DARK := "242421"


static func furnish(zone: Node3D) -> void:
	var point := zone.get_node("LightProbeDummy") as Node3D
	var porter := Stock.place(zone,35,point.position,-.46,1.78,113.)
	if porter:
		point.hide()
		porter.name = "DepotPorter"
		Stock.place(zone,71,point.position+Vector3(.72,0.,-.29),-.63,.72,61.)
		Stock.place(zone,63,point.position+Vector3(.31,0.,.53),.35,.22,39.)
	locker(zone.get_node("SupplyLocker"))
	bunk(zone.get_node("SaveCot"))


static func furnishing(body: Node3D) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = "Fittings"
	pivot.position.y = -body.position.y
	body.get_node("Mesh").hide()
	body.add_child(pivot)
	return pivot


static func locker(body: Node3D) -> void:
	var pivot := furnishing(body)
	var kit := Kit.new()
	kit.place("steel",Vector3(0.,.925,0.),Vector3(.978,1.664,.571),PIPE)
	kit.place("steel",Vector3(0.,1.768,0.),Vector3(1.007,.069,.617),PAINT)
	kit.place("steel",Vector3(0.,.126,0.),Vector3(.99,.078,.602),PAINT)
	for side: float in [-1.,1.]:
		var x := side*.244
		for end: float in [-1.,1.]:
			kit.place("steel",Vector3(x*1.7,.045,.225*end),Vector3(.099,.09,.111),PIPE)
		kit.place("steel",Vector3(x,.948,.294),Vector3(.467,1.54,.03),PAINT)
		kit.place("steel",Vector3(side*.48,.946,0.),Vector3(.031,1.609,.598),PAINT)
		kit.place("steel",Vector3(x,.802,.313),Vector3(.406,.119,.008),"c7b283")
		for h: float in [.287,1.495]:
			for i in 4:
				var p := Vector3(x,h+.042*i,.311)
				kit.place("steel",p,Vector3(.249,.017,.009),DARK)
				kit.place("steel",p+Vector3(0.,.011,.005),Vector3(.261,.014,.013),"425958",Basis(Vector3.RIGHT,.34))
		for y: float in [.305,.92,1.597]:
			kit.place("patinated",Vector3(side*.465,y,.314),Vector3(.02,.103,.02),LATCH)
		kit.place("steel",Vector3(x,1.342,.319),Vector3(.192,.077,.013),PIPE)
		kit.place("steel",Vector3(x,1.342,.327),Vector3(.168,.054,.006),"d9c6a3")
		kit.place("steel",Vector3(side*.074,1.017,.312),Vector3(.088,.172,.028),DARK)
		kit.place("patinated",Vector3(side*.074,1.017,.348),Vector3(.026,.135,.026),LATCH)
		for y: float in [.957,1.077]:
			kit.place("steel",Vector3(side*.074,y,.33),Vector3(.036,.03,.038),LATCH)
	kit.publish(pivot,"wayfinding",Vector3.ONE)
	Stock.place(pivot,61,Vector3(.19,1.804,.016),-.13,.33,48.)
	Stock.place(pivot,67,Vector3(-.202,1.806,.084),.41,.209,39.)


static func bunk(body: Node3D) -> void:
	var pivot := furnishing(body)
	var kit := Kit.new()
	kit.place("steel",Vector3(0.,.306,.0),Vector3(1.957,.049,.879),PIPE)
	for side: float in [-1.,1.]:
		kit.place("patinated",Vector3(0.,.325,.45*side),Vector3(.053,2.,.053),PIPE,Basis(Vector3.BACK,PI*.5))
		for end: float in [-1.,1.]:
			kit.place("patinated",Vector3(side*.846,.144,end*.38),
				Vector3(.046,.362,.046),PIPE,Basis(Vector3.BACK,side*.46))
	kit.place("stone",Vector3(0.,.39,0.),Vector3(1.907,.119,.85),"957653")
	for i in 16:
		kit.place("round",Vector3((i-7.5)*.119,.438,.0),Vector3(.173,.084,.904),"946f49")
	kit.place("round",Vector3(-.665,.49,0.),Vector3(.446,.169,.717),"c2ae87",Basis(Vector3.UP,-.08))
	kit.place("stone",Vector3(.605,.455,0.),Vector3(.604,.067,.866),"545745")
	for x: float in [.38,.434,.779,.832]:
		kit.place("stone",Vector3(x,.491,0.),Vector3(.027,.006,.86),"a1926c")
	kit.publish(pivot,"wayfinding",Vector3.ONE)
	Stock.place(pivot,71,Vector3(.414,.009,.08),-.076,.48,51.)
