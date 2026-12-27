extends RefCounted

# Sunset Service was built in the shallow saddle above the east shoulder.
# The northbound drive and the gap between the pumps are left open.
const Stock = preload("res://world/model_stock.gd")
const ORIGIN := Vector3(-299.,0.,1598.)
const RUST := "843729"
const IRON := "493834"
const SKY := "397271"
const IVORY := "d6c097"
const INK := "29221f"
const ORANGE := "cf782d"
const GRIT := "886850"
const PAD := Rect2(-317.,1558.,56.,64.)
var kit := preload("res://world/civic.gd").new()
var rig := preload("res://world/worksites.gd").new()
var frame := preload("res://world/cities/frontier.gd").new()
var car := preload("res://world/salvage.gd").new()
var root := Node3D.new()
var relief


func ground(x: float,z: float) -> Vector3:
	var at := root.position+Vector3(x,0.,z)
	return Vector3(x,relief.grade(at.x,at.z),z)


func build(parent: Node3D,survey) -> void:
	relief = survey
	root.name = "SunsetService"
	root.position = ORIGIN+survey.depot
	parent.add_child(root)
	rig.kit = kit
	rig.layout = {"root":root}
	frame.rig = rig
	frame.art = kit
	frame.sign.rig = rig
	frame.rng.seed = 64373
	var tip := marquee(ground(-11.5,17.))
	island(ground(-8.,.4))
	garage(ground(1.,-19.))
	var mast := frame.tankhouse(ground(23.,-12.),14.7,3.73,SKY)
	var terminal := ground(16.,11.)
	rig.power(terminal,ground(34.,21.),11.5,2)
	rig.cable(mast-Vector3.UP*4.4,terminal+Vector3.UP*10.7,4.47,.067)
	rig.cable(terminal+Vector3.UP*10.7,tip,3.67,.062)
	rig.cable(terminal+Vector3.UP*9.6,ground(.7,-18.)+Vector3.UP*6.8,3.42,.059)
	wrecks()
	forecourt()
	kit.publish(root,"wayfinding",Vector3.ONE)


func caption(at: Vector3,rot: Basis,text: String,scale: float,col: String) -> void:
	var panel := Label3D.new()
	panel.text = text
	panel.font_size = 112
	panel.pixel_size = scale
	panel.modulate = Color(col)
	panel.outline_size = 5
	panel.outline_modulate = Color(INK)
	panel.transform = Transform3D(rot,at)
	panel.visibility_range_end = 175.
	root.add_child(panel)


func marquee(p: Vector3) -> Vector3:
	var tilt := Basis(Vector3.UP,-.40)*Basis(Vector3.BACK,.061)
	var q := p+Vector3(-.59,10.7,0.)
	rig.base(p,Vector3(2.65,1.44,2.68),GRIT)
	for n: float in [-1.,1.]:
		var a := tilt.x*n*.89
		rig.bar(p+a,q+a+tilt.y*2.3,.56,SKY,"patinated")
		rig.bar(p+a+Vector3.UP*.68,p+a+Vector3.UP*2.43,.71,IRON,"patinated")
	for i in 4:
		var b := q-tilt.y*(i*1.7+2.43)-tilt.z*.06
		rig.bar(b-tilt.x*.91,b+tilt.x*.91-tilt.y*1.72,.107,RUST)
	# A broken sunburst over hammered enamel. Some chasing bulbs still work.
	var sun := q+tilt*Vector3(-1.1,1.62,-.31)
	rig.bar(sun,sun+tilt.z*.27,4.03,ORANGE,"patinated")
	for j in 13:
		if j==2 or j==8:
			continue
		var axis := tilt*Vector3.RIGHT.rotated(Vector3.BACK,j*PI/12.)
		rig.bar(sun+axis*1.5,sun+axis*(4.33 if j%2==0 else 3.13),.22,ORANGE)
	kit.place("steel",q,Vector3(9.2,3.16,.54),RUST,tilt)
	caption(q+tilt.z*.31,tilt,"SUNSET",.0183,"fada9b")
	for side: float in [-1.,1.]:
		var edge := q+tilt*Vector3(-4.57,1.49*side,.3)
		rig.bar(edge,edge+tilt.x*9.15,.107,IVORY)
		for i in 18:
			if (i+int(side))%5==1:
				continue
			kit.place("beacon" if i%3 else "round",edge+tilt.x*(.19+.51*i)+tilt.z*.09,Vector3.ONE*.14,"eab55b")
	var arrow := q+tilt*Vector3(1.5,-2.62,.28)
	kit.place("steel",arrow,Vector3(8.38,1.51,.47),SKY,tilt)
	caption(arrow+tilt.z*.28,tilt,"G A S     •     O I L",.0088,"eee1bc")
	for n: float in [-1.,1.]:
		rig.bar(arrow+tilt*Vector3(3.66,1.69*n,0.),arrow+tilt.x*5.98,.43,IVORY)
	return q+tilt.x*4.49


func island(p: Vector3) -> void:
	rig.base(p-Vector3.UP*.34,Vector3(10.74,1.15,2.23),GRIT)
	for i in 3:
		var pump := p+Vector3(3.77*(i-1),.22,0.)
		var meter := Stock.place(root,50,pump,-.12 if i==0 else .03,2.22,257.)
		if meter:
			Stock.solid(meter,Vector3(.72,1.85,.55))
			continue
		rig.base(pump+Vector3.UP*.52,Vector3(.84,1.13,.66),RUST,"steel")
		kit.place("steel",pump+Vector3.UP*1.49,Vector3(1.01,.89,.8),IVORY)
		kit.place("steel",pump+Vector3(0.,1.47,.41),Vector3(.8,.43,.08),INK)
		rig.bar(pump+Vector3(.49,1.56,.1),pump+Vector3(.85,.16,.14),.082,INK)
		rig.bar(pump+Vector3(.85,.16,.14),pump+Vector3(.94,1.07,.16),.079,INK)
		if i!=1:
			rig.bar(pump+Vector3.UP*1.91,pump+Vector3.UP*2.07,.55,RUST,"patinated")
			kit.place("round",pump+Vector3.UP*2.32,Vector3(.57,.57,.24),IVORY)
	var lid := p+Vector3.UP*5.45
	for side: float in [-1.,1.]:
		var pole := p+Vector3(2.34*side,2.55,-.48)
		rig.base(pole,Vector3(.44,5.29,.42),SKY,"steel")
		for k: float in [-1.,1.]:
			rig.bar(pole+Vector3.UP*1.1,lid+Vector3(3.7*side,-.21,3.91*k),.28,IRON)
	frame.roof(lid,15.,9.65,IVORY,2)
	for s: float in [-1.,1.]:
		var rail := lid+Vector3(0.,.274*s,4.81*s)
		kit.place("steel",rail,Vector3(15.17,.78,.19),RUST)
		kit.place("steel",rail+Vector3(0.,.18,.08*s),Vector3(15.21,.086,.11),IVORY)
	kit.place("steel",lid+Vector3(-7.53,0.,0.),Vector3(.22,.77,9.87),RUST,Basis(Vector3.RIGHT,-.063))
	var rib := lid+Vector3(7.43,-.1,-4.86)
	rig.bar(rib,rib+Vector3(-.09,-3.77,8.2),.36,RUST)


func garage(p: Vector3) -> void:
	frame.warehouse(p,23.6,10.8,5.56,SKY,3)
	var facade := p+Vector3(0.,4.19,5.6)
	kit.place("steel",facade,Vector3(23.9,1.03,.19),RUST)
	caption(facade+Vector3.BACK*.12,Basis.IDENTITY,"S U N S E T       /       M O T O R    S E R V I C E",.0089,"f8dfa0")
	var top := p+Vector3(.7,5.4,1.)
	rig.bar(top,top+Vector3.UP*6.58,.116,IRON)
	for i in 5:
		var hub := top+Vector3.UP*(4.5+.43*i)
		rig.bar(hub-Vector3.RIGHT*(1.61-.22*i),hub+Vector3.RIGHT*(1.61-.22*i),.061,IVORY)
	var awning := p+Vector3(16.,3.98,0.)
	frame.roof(awning,8.94,10.86,RUST,3)
	for s: float in [-1.,1.]:
		rig.bar(awning+Vector3(4.,-.12,4.7*s),awning+Vector3(4.,-6.2,4.7*s),.29,IRON)


func wrecks() -> void:
	for wreck: Vector4 in [Vector4(-14.,-9.,.43,1.),Vector4(2.,-4.9,-1.22,3.),Vector4(16.,-20.,.04,4.)]:
		var at := ground(wreck.x,wreck.y)
		var v := Vector3.FORWARD.rotated(Vector3.UP,wreck.z)
		var ahead := ground(at.x+v.x*1.6,at.z+v.z*1.6)
		var behind := ground(at.x-v.x*1.6,at.z-v.z*1.6)
		car.add(root,(ahead+behind)*.5-Vector3.UP*.074,behind.direction_to(ahead),int(wreck.w))
	for i in 9:
		var p := ground(3.1+i*1.16,6.+sin(i*3.13))
		rig.bar(p-Vector3.UP*.31,p+Vector3.UP*.87,.72,IRON if i%2 else RUST,"patinated")
		for j in 2:
			var rim := p+Vector3.UP*(.21+.42*j)
			rig.bar(rim,rim+Vector3.UP*.07,.754,GRIT,"patinated")


func forecourt() -> void:
	if not Stock.ready():
		return
	# The driver enters from the south. Keep the sign, garage and gas lanes clear.
	Stock.park(root,47,ground(-3.4,4.8),-.86)
	Stock.park(root,45,ground(11.,-8.5),-.19)
	var diner := Stock.place(root,53,ground(6.7,-12.18),-.19)
	Stock.solid(diner,Vector3(2.21,1.33,1.42))
	var bench := Stock.place(root,58,ground(1.38,-12.19),PI*.5)
	Stock.solid(bench,Vector3(.76,.76,2.04))
	var mast := Stock.place(root,57,ground(9.7,18.3)-Vector3.UP*.22,-.43,16.3,575.)
	for x in [-2.47,2.47]:
		for z in [-2.47,2.47]:
			Stock.solid(mast,Vector3(.53,4.64,.53),Vector3(x,0.,z))
	billboard(25.,8.3,-1.05,"")
	billboard(-12.7,-31.5,-.46,"east")
	Stock.park(root,42,ground(24.,-30.)-Vector3.UP*.08,-.21,7.57)
	workshop()
	for i in 5:
		var at := ground(15.1+i*1.47,6.5+sin(i*7.)*2.3)
		Stock.place(root,79,at-Vector3.UP*.08,i*2.22,.43+.19*(i%3),82.)


func billboard(x: float,z: float,yaw: float,piece: String) -> void:
	var board := Stock.place(root,48,ground(x,z)-Vector3.UP*.39,yaw,9.65,580.,piece)
	for post: float in [-3.35,3.35]:
		Stock.solid(board,Vector3(.49,4.31,.49),Vector3(post,0.,0.))


func workshop() -> void:
	if not Stock.available(54):
		return
	var shed := Stock.place(root,54,ground(6.,-32.)-Vector3.UP*.18,-.07,8.31,345.)
	for z: float in [-2.93,2.93]:
		Stock.solid(shed,Vector3(7.9,2.1,.32),Vector3(0.,0.,z))
	for i: int in 6:
		var key := "BarbedFence_LOD2" if i%3 else "Corregated_Fence1"
		var foot := ground(14.1+.08*i,-37.2+i*3.12)-Vector3.UP*.07
		var post := Stock.place(root,54,foot,cos(i)*.035,3.14,239.,key)
		Stock.solid(post,Vector3(.27,1.86,3.04))
	for bin: Vector3 in [Vector3(-2.,0.,-12.3),Vector3(-2.81,0.,-11.96),
			Vector3(12.2,0.,-28.7),Vector3(12.9,0.,-29.1),Vector3(11.8,0.,-29.4)]:
		var key := "BlueBarrel_LOD2" if bin.x<0. or bin.x>12.6 else "RedBarrel_LOD2"
		var barrel := Stock.place(root,54,ground(bin.x,bin.z),bin.x,.94,148.,key)
		Stock.solid(barrel,Vector3(.58,.91,.58))
	for i: int in 5:
		var tire := ground(4.6,-10.6)+Vector3.UP*.242*i
		Stock.place(root,54,tire,2.1*i,.763,124.,"Tyre_LOD2")
