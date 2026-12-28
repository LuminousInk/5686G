extends "res://world/rangers/homestead.gd"

const Cast = preload("res://world/population/cast.gd")
const Resident = preload("res://world/population/resident.gd")
const Wreck = preload("res://world/salvage.gd")
var dust := preload("res://world/population/unpaved.gd").new()
var people: Array[Resident] = []


func hire(key: String,who: String,x: float,z: float,yaw: float,line: String,offer := "",loadout := "",lift := 0.) -> void:
	walk(key,who,[Vector2(x,z)],line,loadout,yaw,offer,lift)


func walk(key: String,who: String,path: Array,line: String,loadout := "",yaw := 0.,offer := "",lift := 0.) -> void:
	var unit := Resident.new()
	body.add_child(unit)
	if unit.setup(world,key,who,path,yaw,line,offer,loadout,lift):
		people.append(unit)
	else:
		unit.free()


func desk(x: float,z: float,yaw: float,role: String,goods: int,metal := false) -> void:
	var b := Basis(Vector3.UP,yaw)
	var p := at(x,z)
	var wood := "6b4530" if not metal else "405553"
	var style := "board" if not metal else "steel"
	part(style,p+Vector3.UP*.894,Vector3(2.71,.105,1.126),wood,b)
	part(style,p+b*Vector3(0,.575,.466),Vector3(2.48,.66,.08),wood,b)
	for i: float in [-1.,1.]:
		for j: float in [-1.,1.]:
			part("steel",p+b*Vector3(i*1.19,.344,j*.419),Vector3(.116,1.108,.141),IRON,b)
	shape(p+Vector3.UP*.425,Vector3(2.61,1.05,1.08),b)
	plank_sign(p+b*Vector3(0,.583,.55),role,2.14,TEAL if not metal else "84341f",yaw,.436)
	var left := p+b*Vector3(-.834,.948,-.031)
	var right := p+b*Vector3(.491,.948,.04)
	if not Stock.place(body,goods,right,yaw-.182,.59,70.):
		part("steel",right+Vector3.UP*.118,Vector3(.438,.231,.374),IRON,b)
	if not Cast.place(body,"terminal",left,yaw+.136,2.41,73.):
		part("steel",left+Vector3.UP*.188,Vector3(.39,.381,.332),IRON,b)
	for j in 3:
		part("board",p+b*Vector3(-.024,.965+.023*j,.064),Vector3(.323,.018,.282),"ccb492",
			b*Basis(Vector3.UP,-.081*j))


func stack(x: float,z: float,yaw := 0.,count := 3) -> void:
	dust.gather(self,x,z,2.26,21)
	var front := Basis(Vector3.UP,yaw)
	var p := at(x,z)
	var base := piece("pallets",p,1.47,yaw)
	var size := Parts.dimensions("pallets")
	var up := .107
	if base:
		up = size.y*1.47/maxf(size.x,size.z)
	else:
		part("board",p+Vector3.UP*.051,Vector3(1.52,.102,1.08),"68483b",front)
	for j in count:
		var c := p+front*Vector3(.338*(j%2*2-1),up+.281+floori(j/2)*.579,0.)
		var b := front*Basis(Vector3.UP,rng.randf_range(-.069,.069))
		var tone: String = ["816146","634539","886944","67553e"][j%4]
		part("board",c,Vector3(.645,.555,.783),tone,b)
		for side: float in [-1.,1.]:
			part("steel",c+b.x*.223*side,Vector3(.041,.571,.806),IRON,b)
			part("board",c+b.y*.246*side,Vector3(.655,.064,.808),tone,b)
		part("steel",c+b.z*.395,Vector3(.231,.106,.013),CREAM,b)
	shape(p+Vector3.UP*(up*.5+.271*ceili(count*.5)),Vector3(1.303,up+.542*ceili(count*.5),.848),front)


func truck(key: String,x: float,z: float,yaw: float,scale_by := .781) -> void:
	var b := Basis(Vector3.UP,yaw)
	dust.park(self,x,z,yaw,1.44*scale_by,.828*scale_by,14.83)
	var a := at(x+b.z.x*1.9,z+b.z.z*1.9)
	var c := at(x-b.z.x*2.,z-b.z.z*2.)
	var forward := c.direction_to(a)
	var right := at(x+b.x.x*1.18,z+b.x.z*1.18)
	var left := at(x-b.x.x*1.18,z-b.x.z*1.18)
	var up := forward.cross(left.direction_to(right)).normalized()
	var p := (a+c+right+left)*.25-Vector3.UP*.016
	var carrier := Cast.place(body,key,p,0.,scale_by,319.)
	if not carrier:
		if not piece("hauler",p,7.52*scale_by,yaw,true):
			Wreck.new().add(body,p,forward,1,up)
		return
	carrier.basis = Basis.looking_at(forward,up,true).scaled(Vector3.ONE*scale_by)
	shape(p+up*1.336*scale_by,Vector3(3.352,2.724,7.412)*scale_by,carrier.basis.orthonormalized())


func vehicle(slot: int,x: float,z: float,yaw: float) -> void:
	var b := Basis(Vector3.UP,yaw)
	if slot not in [45,47]:
		dust.park(self,x,z,yaw,.786,.375,8.764)
	else:
		dust.gather(self,x,z,1.79,17)
	var a := at(x+b.z.x*1.73,z+b.z.z*1.73)
	var c := at(x-b.z.x*1.73,z-b.z.z*1.73)
	var p := (a+c)*.5-Vector3.UP*.057
	var bounds := Stock.dimensions(slot)
	var turn := PI*.5 if bounds.x>bounds.z else 0.
	var model := Stock.park(body,slot,p,yaw+turn)
	if model:
		model.basis = Basis.looking_at(c.direction_to(a),Vector3.UP,true)*Basis(Vector3.UP,turn)
	elif slot in [45,47]:
		piece("cycle",at(x,z),2.52,yaw,true)
	else:
		Wreck.new().add(body,p,c.direction_to(a),posmod(slot,5))


func rubble(x: float,z: float,radius: float,stacks := 9,large := false) -> void:
	dust.gather(self,x,z,radius*1.163,stacks*5)
	for i in stacks:
		var r := sqrt(rng.randf())*radius
		var v := Vector2.from_angle(rng.randf()*TAU)*r
		var span := lerpf(.33,2.24,1.-r/radius)*rng.randf_range(.67,1.16)
		var p := at(x+v.x,z+v.y)
		var yaw := rng.randf_range(-PI,PI)
		var key := "scree_%02d"%rng.randi_range(1,8)
		if i==0 and large:
			key = "bluff"
			span = radius*1.52
			p = at(x,z)
		if not piece(key,p-Vector3.UP*.127*span,span,yaw,span>3.6):
			part("round",p,Vector3(span,.581*span,.696*span),"765644",Basis(Vector3.UP,yaw))
		if i==1 or i==5:
			Stock.place(body,79,p-Vector3.UP*.07,yaw,rng.randf_range(.375,.77),87.)


func advance(dt: float,at_world: Vector3) -> void:
	for unit: Resident in people:
		unit.advance(world,dt,at_world)

func finish() -> void:
	dust.finish(body)
	super.finish()
