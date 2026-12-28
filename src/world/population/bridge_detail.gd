extends "res://world/population/recon.gd"

# The x offsets are surveyed from the Waco sector, increasing to the east.
# The road and sentries stand on the bridge deck. The pullouts and truck
# wheels touch the surrounding dirt. There are no new bodies in the lane.
const CENTER := 77.


static func staff(yard,_key: String) -> void:
	new().fill(yard)


func deck(x: float,z: float,h := 0.) -> Vector3:
	return site.world.sectors.location("waco_bridge",[x,h,z])-site.datum


func fill(yard) -> void:
	open(yard,33307)
	crossing()
	search_lane()
	east_side()
	close()


func crossing() -> void:
	var sign_top := deck(0.,CENTER,8.42)
	gantry(sign_top+Vector3(-8.183,-1.,-.24),sign_top+Vector3(8.183,-1.,-.24),1.79,13,.142,IRON)
	wire(sign_top+Vector3(-8.11,1.51,0),sign_top+Vector3(8.11,1.51,0),1.19,.048)
	site.plank_sign(sign_top,"TEXAS   BROTHERHOOD",13.26,INK,0.,1.83)
	site.plank_sign(sign_top+Vector3(0,-.067,-.46),"STOP   FOR   INSPECTION",13.32,SLATE,PI,1.83)
	site.plank_sign(sign_top+Vector3(0,-2.936,-.59),"WACO",7.73,INK,PI,1.129)
	for side: int in [-1,1]:
		var edge := deck(side*7.671,CENTER,9.994)
		beam(edge-Vector3.UP*4.154,edge,.242,STEEL)
		beam(edge-Vector3.UP*1.76,edge+Vector3(1.84*side,-4.87,-1.42),.153,OXIDE)
		stack_light(edge-Vector3.UP*.473,-.04*side,2)
		var side_pole := deck(13.47*side,79.18,9.84)
		beam(side_pole-Vector3.UP*10.541,side_pole+Vector3.UP*.61,.212,IRON)
		ensign(side_pole,.063*side,2.48,7.74,side+2)
		wire(side_pole,edge,1.371,.038)
		wire(side_pole-Vector3.UP*.848,edge-Vector3.UP*.374,1.726,.061)
		beam(side_pole-Vector3.UP*3.88,deck(11.452*side,76.93,2.7),.141,OXIDE)
		var watch := deck(side*9.979,75.,4.373)
		site.hire("tex_bos-1" if side==1 else "recon","Knight Hayes" if side==1 else "Scout Moss",
			watch.x,watch.z,-.28*side,"Count the taillights on the way back. Three trucks came up, two came down.",
			"","",watch.y-at(watch.x,watch.z).y)
		for j in 5:
			var box := watch+Vector3(side*1.897,.646,j*1.22-2.473)
			k.place("flaking",box,Vector3(.139,.944,1.186),SLATE if j%2==1 else MOSS)
		var pivot := deck(side*5.62,79.,1.4)
		var arm := pivot+Vector3(-side*.437,4.398,1.83)
		beam(pivot-Vector3.UP*1.76,pivot+Vector3.UP*.69,.186,SOOT)
		k.place("flaking",pivot,Vector3(.82,.749,.63),SOOT)
		for j in 11:
			beam(pivot.lerp(arm,j/11.),pivot.lerp(arm,(j+1.)/11.),.162,OXIDE if j%2 else MEDAL)
		k.place("beacon",arm,Vector3(.19,.23,.23),RED)
		for j in 3:
			var lamp := deck(side*5.83,82.44+j*4.64,2.74)
			beam(lamp-Vector3.UP*1.21,lamp+Vector3.UP*.164,.086,SOOT)
			k.place("beacon",lamp,Vector3(.178,.223,.178),RED if j==1 else LAMP)
		bags.run(site,Vector2(side*7.67,79.17),Vector2(side*12.74,79.58),4)
		bags.run(site,Vector2(side*13.66,79.58),Vector2(side*14.51,74.98),3)
		site.dust.gather(site,13.91*side,80.82,2.63,68)
		site.rubble(11.32*side,81.64,1.834,8)
	light(deck(1.85,77.629,4.52),7.86)
	site.hire("t51","Knight Graves",5.16,75.66,-.972,
		"Empty hands on the deck. They'll tag the load on the south side.","","",deck(5.16,75.66).y-at(5.16,75.66).y)


func search_lane() -> void:
	# Westbound traffic can peel off to a covered weigh pad. The gantry is
	# tall enough for the owner's truck and includes a hoist for seized cargo.
	var roof := at(-16.03,91.21,5.364)
	for side: int in [-1,1]:
		for end: int in [-1,1]:
			var c := roof+Vector3(4.867*side,0,5.022*end)
			var p := at(c.x,c.z)
			beam(p-Vector3.UP*.317,c+Vector3.UP*.924,.234,OXIDE)
			beam(c-Vector3.UP*1.778,c+Vector3(-side*1.67,0,0),.194,MOSS)
			site.part("flaking",p+Vector3.UP*.436,Vector3(1.06,1.263,.945),MOSS,Basis.IDENTITY,true)
			for j in 3:
				k.place("steel",p+Vector3.UP*(1.177+j*.251),Vector3(.354,.192,.364),GOLD if j%2==0 else SOOT)
			if end==1:
				stack_light(c+Vector3.UP*.649,.09*side,2)
			if side==1:
				gantry(c+Vector3.LEFT*9.723,c,.89,9,.117,STEEL)
			if end==1:
				gantry(c+Vector3.FORWARD*10.04,c,.88,9,.113,IRON)
		var ground := at(roof.x+side*3.03,roof.z)
		for n in 8:
			var stripe := at(ground.x,ground.z+n*1.5-5.,.059)
			k.place("flaking",stripe,Vector3(.18,.047,.941),MEDAL)
	for j in 13:
		if j in [2,7,8,11]:
			continue
		var p := roof+Vector3((j-6)*.787,.891-.024*j,.241)
		k.place("steel",p,Vector3(.823,.097,10.831),FLAKE[j%6],Basis(Vector3.RIGHT,.077*sin(j)))
		k.place("steel",p+Vector3(.33,.113,0),Vector3(.074,.139,10.847),OXIDE)
	site.plank_sign(roof+Vector3(.021,-.16,5.711),"FREIGHT    /    01",7.854,INK,.0,1.221)
	site.plank_sign(roof+Vector3(.0,-.14,-5.41),"WEIGH    /    01",8.092,SLATE,PI,1.36)
	light(roof-Vector3.UP*1.627,7.166)
	site.truck("cargo",-16.046,90.273,2.989,.922)
	site.desk(-22.67,93.221,1.122,"PAPERS",61,true)
	site.hire("recon","Inspector Ames",-23.73,92.75,1.125,
		"I sign the manifest after the driver opens the crate. Never before.","rounds","case")
	site.hire("porter-lon_star-2","Driver Len",-18.816,95.21,-1.133,
		"Three stops since Hillsboro for the same crate of spark plugs.","parts","case")
	site.stack(-22.832,96.412,.362,4)
	site.stack(-24.574,96.017,.091,3)
	site.piece("barrels",at(-23.592,88.181),1.586,.17,true)
	site.vehicle(44,-16.018,106.24,-2.718)
	site.dust.park(site,-15.133,99.749,-.524,1.077,.531,18.7)
	fence(Vector2(-26.58,72.17),Vector2(-26.34,110.838),9,2.633,5)
	bags.run(site,Vector2(-10.767,100.76),Vector2(-9.73,89.61),3)
	for i in 5:
		var x := -23.64+.967*sin(i)
		var z := 75.431+8.49*i
		site.rubble(x,z,2.7,12,i%3==0)


func east_side() -> void:
	var mast := array(at(18.511,83.107),11.36,.31)
	wire(mast,deck(13.47,79.18,9.84),1.92,.046)
	var lamp := at(31.211,88.96,6.727)
	beam(lamp-Vector3.UP*7.331,lamp,.174,IRON)
	stack_light(lamp,-1.18,3)
	wire(mast,lamp,2.634,.057)
	wire(lamp,at(22.,71.,2.971),1.222,.057)
	site.truck("water",24.418,83.217,-1.07,.941)
	site.piece("barrels",at(20.124,88.731),2.33,.46,true)
	site.stack(29.844,86.218,.23,2)
	site.vehicle(46,27.47,98.83,2.968)
	site.vehicle(45,14.818,88.397,.344)
	bags.run(site,Vector2(34.617,83.461),Vector2(35.72,76.36),4)
	bags.run(site,Vector2(35.72,76.36),Vector2(30.163,75.43),3)
	site.piece("pallets",at(30.724,79.391),2.134,.05)
	fence(Vector2(14.861,99.173),Vector2(34.717,100.513),6,2.69,3)
	site.hire("porter-carbon-2","Etta Brown",21.162,86.614,-.779,
		"That tank has to get to Connally by sunset. Make it quick.","canteen","case")
	site.hire("tex_bos-1","Corporal Inez",14.851,93.451,-1.522,
		"Axle crew on the far side, water on this side. Try not to mix them up.")
	site.dust.park(site,23.877,92.471,.47,1.097,.433,14.872)
	for j in 7:
		site.dust.gather(site,9.39+.875*sin(j*3.1),85.747+j*4.867,2.41,38)
		if j%2==1:
			site.rubble(11.714,85.647+j*4.831,2.46,9)
	site.rubble(32.49,104.63,3.45,13,true)
	site.rubble(19.17,102.819,2.917,12)
