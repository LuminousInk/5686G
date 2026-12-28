extends RefCounted

const Homestead = preload("res://world/rangers/homestead.gd")
const Blueprint = preload("res://world/rangers/buildings.gd")
const Crew = preload("res://world/rangers/crew.gd")
const RangeBook = preload("res://world/rangers/range.gd")
const Crops = preload("res://world/rangers/crops.gd")
const Stock = preload("res://world/model_stock.gd")
const IRON := "433c37"
const OXIDE := "984d34"
const GREEN := "295853"
const CREAM := "dbc292"
const ZINC := "837b6b"
const WOOD := "765039"
var lot := Homestead.new()
var works := Blueprint.new(lot)
var info: Dictionary


func build(world,id: String) -> void:
	info = RangeBook.sites[id]
	var root: Node3D = world.sectors.loaded[id]
	lot.begin(world,root,id.to_upper(),root.global_position,info.angle)
	if info.kind=="Village":
		entrance(31.5,13.6)
		village(id=="elgin_switch")
	else:
		entrance(21.3,8.4)
		farm(id)
	weathering()
	preload("res://world/rangers/occupation.gd").new().stock(lot,info)
	lot.finish()


func entrance(z: float,w: float) -> void:
	var village: bool = info.kind=="Village"
	var height := 6.65 if village else 5.18
	if not village and info.id!="brushy_wells":
		var side := -1. if info.id=="bee_cave" else 1.
		var board := lot.at(side*8.611,z+.868)+Vector3.UP*2.792
		var spin := .221*side
		for s: float in [-1.,1.]:
			var post := board+Basis(Vector3.UP,spin).x*(s*2.73)
			var heel := lot.at(post.x,post.z)-Vector3.UP*.23
			lot.beam(heel,post+Vector3.UP*.74,.21,WOOD,"board")
			lot.shape((heel+post)*.5,Vector3(.218,post.y-heel.y+.75,.218))
		lot.plank_sign(board+Vector3.BACK*.216,info.title.to_upper(),6.95,GREEN,spin,1.13)
		lot.plank_sign(board+Vector3(0,-1.055,.184),"RANGER  FARMS",4.72,OXIDE,spin,.683)
		var pole := lot.at(-side*4.029,z)
		lot.beam(pole-Vector3.UP*.23,pole+Vector3.UP*5.4,.184,IRON)
		lot.poster(pole+Vector3.UP*5.231,side,.737)
		directions()
		return
	var p := lot.at(0,z)+Vector3.UP*height
	for side: float in [-1.,1.]:
		var x := (.5*w-.377)*side
		var post := lot.at(x,z)
		var top := p+Vector3(x,.77 if info.id!="buda_crossing" else 1.745,0.)
		lot.beam(post-Vector3.UP*.58,top,.31,WOOD,"board")
		lot.beam(post-Vector3.UP*.4,post+Vector3.UP*.956,.407,IRON)
		lot.shape((post+top)*.5,Vector3(.359,top.y-post.y,.359))
		lot.beam(top-Vector3.UP*2.34,top-Vector3(side*1.644,.737,0),.17,ZINC)
		if village:
			var spare := lot.at(x+side*.862,z-.72)
			lot.beam(spare-Vector3.UP*.26,top+Vector3(side*.85,.086,-.58),.243,IRON)
			lot.poster(p+Vector3(side*(w*.5+.315),.29,.35),side,.81)
		lot.lamp(p+Vector3(side*w*.292,.76,.488))
	if info.id=="buda_crossing":
		for j in range(0,12):
			var a := p+Vector3(w*(j/12.-.5),.482 if j%2==0 else 1.671,0.)
			var b := p+Vector3(w*((j+1.)/12.-.5),1.671 if j%2==0 else .482,0.)
			lot.beam(a,b,.115,ZINC)
		lot.part("steel",p+Vector3.UP*1.69,Vector3(w+.42,.18,.33),OXIDE)
		lot.part("steel",p,Vector3(w+.52,.96,.265),IRON)
	else:
		lot.part("board",p,Vector3(w+.35,.64,.286),WOOD)
	var enamel := "863f2f" if info.id=="buda_crossing" else GREEN
	lot.plank_sign(p+Vector3(0,.131,.183),info.title.to_upper(),w*.917,enamel,0.,1.34 if village else 1.)
	lot.plank_sign(p+Vector3(0,1.165,.167),"TEXAS  RANGERS",5.43,OXIDE,0.,.652)
	lot.part("board",p+Vector3(0,1.,0),Vector3(4.52,.742,.212),WOOD)
	directions()


func directions() -> void:
	# Guide the turn from the surveyed public road. No posts in the wheel tracks.
	var sign := lot.at(-4.87,info.length-13.)
	lot.part("board",sign+Vector3.UP*1.34,Vector3(.16,3.12,.16),WOOD,Basis.IDENTITY,true)
	lot.plank_sign(sign+Vector3.UP*2.28+Vector3.BACK*.13,info.title.to_upper(),4.466,OXIDE,.04,.761)
	lot.plank_sign(sign+Vector3.UP*1.54+Vector3.RIGHT*.13,"NEW  AUSTIN",3.57,GREEN,PI*.5,.588)


func cistern(x: float,z: float,r: float,high: float,base_h: float,paint: String) -> Vector3:
	var tank := lot.at(x,z)+Vector3.UP*base_h
	for i in 8:
		var arm := Vector3.BACK.rotated(Vector3.UP,i*PI*.25)
		var mount := tank+arm*(r*.79)
		var toe := lot.at(mount.x,mount.z)-Vector3.UP*.29
		lot.beam(toe,mount,.206,IRON)
		lot.beam(toe,tank+arm.rotated(Vector3.UP,PI*.25)*(r*.8),.073,OXIDE)
	lot.part("drum",tank+Vector3.UP*(high*.5),Vector3(r*2.,high,r*2.),paint)
	lot.shape(tank+Vector3.UP*((high-base_h)*.5),Vector3(1.61*r,high+base_h,1.61*r))
	for j in 6:
		lot.part("drum",tank+Vector3.UP*(j*.2*high),Vector3(r*2.05,.109,r*2.05),IRON)
	var top := tank+Vector3.UP*high
	lot.part("calotte",top,Vector3(r*2.129,r*.78,r*2.129),ZINC)
	for side in [-1.,1.]:
		lot.beam(tank+Vector3(.26*side,-base_h+.5,-r-.25),top+Vector3(.26*side,.65,-r-.25),.072,IRON)
	for j in floori((base_h+high)/.36):
		var at := tank+Vector3(0,-base_h+.53+j*.36,-r-.25)
		lot.part("steel",at,Vector3(.56,.057,.071),OXIDE)
	var brand := "WATER"
	if info.id=="elgin_switch" and z>0.:
		brand = "MAIZE" if x<19. else "SEED"
	elif info.id=="creedmoor":
		brand = "PUMP  3"
	elif info.id=="bee_cave":
		brand = "RAIN"
	lot.plank_sign(tank+Vector3(0,high*.46,r+.159),brand,r*1.726,GREEN,0.,minf(1.,r*.39))
	return tank


func mill(x: float,z: float,high: float) -> void:
	var p := lot.at(x,z)
	var asset := Stock.place(lot.body,57,p-Vector3.UP*.231,.287,high,578.)
	if asset:
		Stock.solid(asset,Vector3(2.47,2.76,2.47))
		return
	var hub := p+Vector3.UP*high*.77
	for ax: float in [-1.61,1.61]:
		for az: float in [-1.61,1.61]:
			lot.beam(lot.at(x+ax,z+az)-Vector3.UP*.197,hub,.166,IRON)
			for k in 5:
				var base := p+Vector3(ax,k*high*.118,az)*(Vector3.ONE-Vector3(1,0,1)*(.154*k))
				var far := p+Vector3(-ax,(k+1)*high*.118,az)*(Vector3.ONE-Vector3(1,0,1)*(.154*(k+1)))
				lot.beam(base,far,.09,OXIDE)
	lot.shape(p+Vector3.UP*1.18,Vector3(2.53,2.36,2.53))
	for i in 20:
		var b := Basis(Vector3.FORWARD,i*PI*.1)
		lot.beam(hub,hub+b.y*3.365,.086,IRON)
		lot.part("steel",hub+b.y*2.51,Vector3(.612,1.786,.065),OXIDE if i%6==1 else ZINC,b*Basis(Vector3.UP,.47))


func village(north: bool) -> void:
	var watch_side := -1. if north else 1.
	var guard := works.lookout(12.09*watch_side,25.84,-watch_side*.31,5.21 if north else 7.41)
	Crew.add(lot,guard,info.id,"Gate watch","greet",.22,true,"",false)
	lot.rail(Vector2(-29.,31.5),Vector2(-6.45,31.5),true,1.73)
	lot.rail(Vector2(6.45,31.5),Vector2(29.,31.5),true,1.73)
	for side in [-1.,1.]:
		lot.rail(Vector2(29.*side,31.5),Vector2(29.*side,-26.),false,1.51)
		lot.rail(Vector2(29.*side,-26.),Vector2(4.5*side,-26.),true,1.39)
		var hut := works.cabin(21.42*side,6.64 if north else 1.83,-side*PI*.5,OXIDE if side>0 else ZINC,"")
		lot.poster(hut+Vector3(side*1.68,2.94,.0),side,.524,-side*PI*.5)
		works.cabin(19.53*side,-16.37,side*.227,GREEN if side<0 else WOOD,"",4.121,3.24)
	var bulk := cistern(9.532,-18.38,2.773,6.36 if north else 4.17,4.77 if north else 2.23,OXIDE if north else ZINC)
	var hall := works.cabin(-7.82,-18.11,.0,GREEN if north else OXIDE,"GRAIN  EXCHANGE" if north else "CARAVAN  CLINIC",5.17,3.44)
	lot.wire(hall+Vector3.UP*5.73,bulk+Vector3.UP*2.91,2.63)
	lot.shade(-8.67,-2.713,7.17,5.181,3.61,ZINC if north else GREEN)
	var p := lot.at(-7.47,-.315)
	lot.part("board",p+Vector3.UP*.391,Vector3(2.65,.795,.863),WOOD,Basis.IDENTITY,true)
	lot.plank_sign(p+Vector3(0,.616,.509),"GRAIN" if north else "FIRST  AID",2.317,OXIDE,0.,.51)
	Crew.add(lot,lot.at(-6.69,-1.383),info.id,info.chief,"counter",.204,false)
	Crew.add(lot,lot.at(4.34,26.175),info.id,"Sam Reeve" if north else "Mae Nolan","greet",-.48,true,info.note)
	Crew.add(lot,lot.at(-12.037,3.93),info.id,"Kit Brooks" if north else "Red Neal","greet",.765,false,
		"Two measures of food earn seven caps here." if north else "Moss keeps five caps aside for every bandage.")
	if north:
		cistern(16.9,19.767,2.611,8.06,.539,"b3966b")
		cistern(22.838,19.767,2.613,6.71,.587,"987357")
		mill(-21.1,21.204,16.1)
		lot.piece("hauler",lot.at(10.36,3.1)-Vector3.UP*.12,5.76,1.28,true)
		for j in 4:
			lot.piece("pallets",lot.at(8.84+2.36*j,-6.1),1.837,.176*j,true)
	else:
		lot.shade(16.5,14.135,11.13,8.16,4.48,OXIDE)
		Stock.place(lot.body,50,lot.at(18.,11.4),-.61,2.17)
		lot.piece("roadster",lot.at(18.45,16.2),4.82,.23,true)
		lot.piece("transformer",lot.at(-13.23,18.95),2.633,1.56,true)
		works.cabin(-21.15,20.33,1.712,IRON,"BED  &  TACK",3.97,3.75)
		lot.piece("dispenser",lot.at(-14.6,7.37),2.3,1.11,true,true)
	lot.piece("outfitter",lot.at(-10.62,-2.62)-Vector3.UP*.076,3.041,.052)
	lot.piece("lamp_6",lot.at(5.63,12.35)-Vector3.UP*.387,6.57,-.6,false,true)


func farm(id: String) -> void:
	var west := id=="bee_cave"
	var crop := id=="creedmoor"
	var p := works.cabin(-13.54,-6.442,.39,GREEN if west else (OXIDE if crop else ZINC),
		"PRICKLY  PEAR" if west else ("SEED  HOUSE" if crop else "PUMP  HOUSE"),4.74,3.496)
	lot.poster(p+Vector3(-3.184,3.641,-1.37),1.,.652,.39)
	lot.shade(-8.625,11.721,6.586,4.596,3.251,OXIDE if west else ZINC)
	var height := 2.44 if crop else 3.516
	var cis := cistern(-20.977,-15.952,2.057,height,1.22 if west else 2.061,GREEN)
	if not west:
		mill(-19.26,9.058,13.75 if crop else 18.75)
	else:
		var lip := works.lookout(-18.235,10.966,-.273,2.723)
		lot.wire(lip+Vector3.UP*3.227,cis+Vector3.UP*1.98,1.91)
	lot.rail(Vector2(-24.,20.1),Vector2(-4.,20.1))
	lot.rail(Vector2(-24.,20.1),Vector2(-24.,-20.87))
	lot.rail(Vector2(4.,20.1),Vector2(24.56,20.1))
	lot.rail(Vector2(24.56,20.1),Vector2(24.56,-19.42))
	lot.rail(Vector2(24.56,-19.42),Vector2(4.83,-19.42))
	var bin := lot.at(-5.507,8.471)
	lot.part("board",bin+Vector3.UP*.421,Vector3(2.63,.821,1.135),WOOD,Basis.IDENTITY,true)
	lot.plank_sign(bin+Vector3(0,.576,.625),"HARVEST" if crop else ("PEARS" if west else "WATER"),2.383,GREEN,0.,.49)
	Stock.place(lot.body,68,bin+Vector3.UP*.822,.39,.65)
	Crew.add(lot,lot.at(-3.77,8.768),id,info.chief,"counter",.565,false)
	Crew.add(lot,lot.at(3.67,15.43),id,"Ranger Ash" if crop else ("Ranger Lark" if west else "Ranger Clay"),"greet",-.35,true,info.note)
	var pump := lot.at(-6.1,-8.63)
	lot.piece("cistern",pump,2.19,.07,true,true)
	var last := lot.at(5.22,-16.)+Vector3.UP*.255
	for seg in 17:
		var point := lot.at(5.22,-14.+2.*seg)+Vector3.UP*.255
		lot.beam(last,point,.172,IRON,"drum")
		lot.beam(point,point-Vector3.UP*.446,.105,WOOD,"board")
		lot.beam(point,point+Vector3.RIGHT*.61,.079,OXIDE,"drum")
		last = point
	Crops.new().cultivate(lot,id)
	if west:
		for j in [-16.,-7.,3.,17.]:
			for k in 13:
				var wall := lot.at(6.5+k*1.32,j)
				lot.part("stone",wall,Vector3(1.331,1.03,.581),"977b58",Basis.IDENTITY,true)


func weathering() -> void:
	for a in [[-5.8,17.78],[-15.34,13.34],[-6.95,4.156],[5.42,-12.944]]:
		var p := lot.at(a[0],a[1])
		var key: String = ["barrels","paint_tins","pallets","cans"][lot.rng.randi_range(0,3)]
		lot.piece(key,p-Vector3.UP*.08,1.38,lot.rng.randf_range(-.41,.79))
		for i in 7:
			var chip := lot.at(p.x+lot.rng.randfn(0,1.38),p.z+lot.rng.randfn(0,1.22))
			lot.part("stone",chip,Vector3(.256,.163,.156),"866143",Basis(Vector3.UP,i*.761))
