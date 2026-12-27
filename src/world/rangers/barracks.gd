extends RefCounted

const Home = preload("res://world/rangers/homestead.gd")
const Crew = preload("res://world/rangers/crew.gd")
const Art = preload("res://world/rangers/buildings.gd")
const Stock = preload("res://world/model_stock.gd")
const DARK := "38322f"
const GREEN := "305350"
const IRON := "814426"


# Operate from the existing UT Tower, Congress Radio and East Side tower.
# The contact is on the street side, so the duty post works even without
# the optional city pack. Each post unloads with the Capitol sector.
static func deploy(world,root: Node3D) -> void:
	var data := preload("res://world/rangers/range.gd").OFFICES
	for key: String in data:
		var row: Array = data[key]
		var lot := Home.new()
		var p := Vector3(row[2],0,row[3])
		p.y = world.relief.grade(p.x-world.position.x,p.z-world.position.z)
		lot.begin(world,root,"Ranger_"+key,p,row[4])
		match key:
			"ut": arsenal(lot)
			"east": lookout(lot)
			"radio": transmitter(lot)
		lot.finish()


static func desk(lot,id: String,x: float,z: float,caption: String) -> Vector3:
	var p: Vector3 = lot.at(x,z)
	var heading := 0.
	for s: float in [-1.,1.]:
		var base: Vector3 = lot.at(x+s*1.58,z)
		var upper: Vector3 = p+Vector3(s*1.58,3.46,0)
		lot.beam(base-Vector3.UP*.23,upper,.14,DARK)
		lot.shape((base+upper)*.5,Vector3(.164,upper.y-base.y,.164))
		lot.beam(upper-Vector3.UP*.88,upper-Vector3(s*.735,.05,0),.084,IRON)
	lot.plank_sign(p+Vector3(0,3.128,.067),caption,3.57,GREEN,heading,.695)
	lot.lamp(p+Vector3(0,2.696,-.22))
	var info: Array = Crew.Service.DUTY[id]
	Crew.add(lot,lot.at(x-.28,z-.46),id,info[0],"issue",heading)
	var bin := p+Vector3(.91,.07,.03)
	lot.part("board",bin+Vector3.UP*.38,Vector3(1.02,1.04,.97),"695339",Basis.IDENTITY,true)
	lot.part("steel",bin+Vector3.UP*.955,Vector3(1.16,.061,1.02),IRON)
	lot.poster(p+Vector3(-2.077,3.434,.0),1.,.48)
	return bin+Vector3.UP*.99


static func arsenal(lot) -> void:
	var desk_top := desk(lot,"ut",1.33,10.05,"UT   /   SUPPLY")
	lot.shade(1.33,8.84,4.77,2.93,3.57,"774736")
	for j in 2:
		if not Stock.place(lot.body,71,desk_top+Vector3.UP*.38*j,-.22+j*.39,.576,94.):
			lot.part("steel",desk_top+Vector3.UP*(.155+j*.31),Vector3(.56,.31,.43),GREEN)
	lot.piece("pallets",lot.at(4.79,9.417),2.,.125,true)
	lot.piece("oil_drums",lot.at(4.95,7.38),1.86,-.283,true)
	lot.poster(lot.at(3.57,6.51)+Vector3.UP*10.066,1.,1.22)
	lot.poster(lot.at(-3.57,6.51)+Vector3.UP*10.066,-1.,1.22)
	lot.plank_sign(lot.at(0.,6.597)+Vector3.UP*5.77,"TEXAS   RANGERS",8.47,GREEN,0.,1.045)


static func transmitter(lot) -> void:
	var shelf := desk(lot,"radio",3.196,10.782,"RANGER   /   KTXR")
	lot.part("steel",shelf+Vector3.UP*.213,Vector3(1.,.436,.614),DARK)
	for j in 4:
		var front := shelf+Vector3(-.273+.18*j,.135,.322)
		lot.part("drum",front,Vector3(.101,.057,.101),"b89354",Basis(Vector3.RIGHT,PI*.5))
	lot.part("lamp",shelf+Vector3(.012,.304,.311),Vector3(.705,.09,.037),"bf8145")
	var foot: Vector3 = lot.at(5.982,8.261)
	var top := foot+Vector3.UP*17.8
	lot.beam(foot-Vector3.UP*.31,top,.124,DARK,"drum")
	for s: float in [-1.,1.]:
		var toe: Vector3 = lot.at(5.982+s*.648,8.261)
		lot.beam(toe,top,.104,IRON)
		for i in 9:
			var arm := toe.lerp(top,i*.1)
			lot.beam(arm,foot.lerp(top,(i+1)*.1),.051,DARK)
		var pylon := top-Vector3.UP*(1.72+s*.81)
		lot.beam(pylon-Vector3.RIGHT*1.515,pylon+Vector3.RIGHT*1.515,.072,IRON)
	lot.wire(top-Vector3.UP*3.76,shelf+Vector3.UP*.418,.935,.034)
	lot.part("beacon",top,Vector3(.177,.29,.177),"c64227")


static func lookout(lot) -> void:
	var perch := Art.new(lot).lookout(-6.93,7.6,.2,4.36)
	Crew.add(lot,perch,"east","Watchman","greet",.343,true,"",false)
	var bench := desk(lot,"east",3.41,10.23,"EAST   WATCH")
	lot.piece("pallets",lot.at(-3.85,10.14),2.56,.067,true)
	lot.piece("wire",lot.at(6.03,9.33),3.25,1.12)
	lot.wire(perch+Vector3.UP*2.94,bench+Vector3.UP*2.4,.528,.04)
	Stock.place(lot.body,71,bench,0.,.797,75.)
