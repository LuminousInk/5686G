extends RefCounted

# The street survey supplies a vacant stretch of sidewalk and the width of
# the road. Local X follows the kerb, +Z points away from traffic.
const CARDS := "res://world/population/curbs.json"
const FORENAMES := ["Gray","Tommy","Ruby","Mick","Dallas","Dell","Sandy","Val","Skipper","Jesse","Amar",
	"Billie","Lee","Perry","Mac","Charlie","Rio","Ash","Will","Jackie","Bird","Pat","Rae","Sparky"]
const SURNAMES := ["Everett","Moon","Dunn","White","Nash","Ramírez","Herring","Todd","Fields","Ford","Lowry",
	"Cortez","Campbell","Reed","Pena","Contreras","Hodge","Jackson","Tsai","Martel","Wright","Rojas","Holt"]
const DOGS := ["Pearl","Lime","Skillet","Chili","Beau","Milo","Mercy","Peaches","Boone","Copper","Lucy","Butter"]
const LINES := {
	"austin":[
		"Pike sent a detail up to the old university. They had to carry all that brass by hand.",
		"You'll hear Congress Radio before you see the tower.",
		"East Watch keeps a lamp on for the last patrol.",
		"We only get fresh corn when somebody drives up from Creedmoor.",
		"Elgin pays seven caps for two measures of food. Don't let anyone skim a cap.",
		"You hurt? The clinic at Buda still has clean needles."],
	"antone":[
		"Last night a whole line of lamps came on along the River Walk.",
		"Keep a scarf over your mouth when you pass the old refinery.",
		"Once the river gets that green scum, even the dogs leave it alone.",
		"I traded a copper kettle for this spot. Sun never hits it after noon.",
		"Don't follow the pipes into the mission yard after sundown.",
		"We tie a bell to the pump handle. Saves a lot of walking."],
	"waco":[
		"My brother counts axles on the bridge. That's how we know what to charge.",
		"The water line snapped under the old mill. Two whole blocks are bone dry.",
		"Fort Hood's close. You can hear the gears grinding when the wind turns.",
		"The co-op's still trading grain. Go early if you want a full sack.",
		"I saw three sets of tracks down by the rail bed. None of them wore boots.",
		"Every rainstorm turns up another suitcase in the reeds."],
	"dfw":[
		"Watch your step. There's basement under half this street.",
		"Every stamped tin up here passes through the Stockyards twice.",
		"I sleep downwind of the Dome. At least the fans drown out the sirens.",
		"We used to run salvage through Dealey. Then the meters started clicking.",
		"Came in from Carswell with a box of relays. Gone before lunch.",
		"There's a clean spring south of the crater. Good luck getting a turn."]}
const WORK := {
	"austin":["porter-pecos-1","porter-choctaw-2","porter-lon_star-2","porter-baggers-1"],
	"antone":["porter-los-1","porter-bayou-1","porter-carthage-1","porter-eden-2"],
	"waco":["porter-houston-1","porter-ironmongers-1","porter-pecos-2","porter-bayou-1"],
	"dfw":["porter-carbon-2","porter-baggers-1","porter-ironmongers-1","porter-pecos-2"]}
const GUARDS := {
	"austin":["ranger","lon_star-1","lon_star-2","patrolmen-1","patrolmen-2"],
	"antone":["rose-1","los-1","choctaw-2","alamo-1","carthage-1"],
	"waco":["recon","tex_bos-1","austin-2","coalition-2","shale-1"],
	"dfw":["baggers-2","tubeheads-2","pecos-1","lodge-1","carbon-2"]}


static func register(catalog) -> void:
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CARDS))
	var sequence := 0
	for district: String in atlas:
		for row: Array in atlas[district]:
			var point := Vector2(row[0],row[1])
			var code := "%s_%d_%d"%[district,int(point.x),int(point.y)]
			var edge := 6.01 if row[3] else 4.33
			catalog.register(code,point,row[2],populate.bind(district,edge,sequence,bool(row[4])),202.)
			sequence += 1


static func local_name(index: int) -> String:
	return FORENAMES[index%FORENAMES.size()]+" "+SURNAMES[(index*7+floori(index/FORENAMES.size()))%SURNAMES.size()]


static func populate(s,key: String,district: String,z: float,number: int,room: bool) -> void:
	# Keep the locals, ownership and wear stable across streaming and saves.
	var n := key.hash()
	var role: String = WORK[district][posmod(n/17,4)]
	var watch: String = GUARDS[district][posmod(n/59,5)]
	var speaker := local_name(number)
	var other := local_name(number+251)
	var line: String = LINES[district][posmod(n/37,6)]
	var second: String = LINES[district][posmod(n/37+3,6)]
	var dog: String = DOGS[posmod(n/97,DOGS.size())]
	var path := [Vector2(-9.73,z+.196),Vector2(-2.,z-.232),Vector2(3.9,z+.097),Vector2(9.36,z-.013)]
	var side := -1. if number%2 else 1.
	var goods: String = ["case","power","food","parts","aid"][posmod(n/71,5)]
	var theta: float = s.rng.randf_range(-.213,.218)
	yard(s,district,z,n,room)
	match posmod(n,12):
		0:
			s.walk(role,speaker,path,line,goods)
			s.stack(-7.,z+2.188,theta,2)
			s.piece("barrels",s.at(8.33,z+2.12),1.692,theta)
		1:
			s.vehicle([39,41,44,46][number%4],4.,z+2.063,-PI*.5+theta)
			s.hire("porter-ironmongers-1",speaker,.642,z+2.286,-2.356,line,"tire","parts")
			s.piece("oil_drums",s.at(-1.237,z+2.379),1.497,theta)
			s.walk(watch,other,path,second)
		2:
			s.hire(role,speaker,3.552,z+1.97,2.293,line,"",goods)
			s.hire(watch,other,4.709,z+.892,-.799,second)
			s.vehicle(45,-3.875,z+1.83,.349)
			s.stack(6.333,z+2.086,theta,2)
		3:
			s.walk("dog",dog,path,"A pair of dusty ears prick up as you approach.")
			s.piece("skip",s.at(4.67,z+1.991),2.461,theta)
			s.rubble(7.288,z+2.447,1.898,6)
		4:
			s.shade(.7,z+2.773,4.709,3.21,2.68,"624238" if district=="dfw" else "58645b")
			s.desk(.7,z+2.,PI,"COLD  WATER" if number%2 else "PARCELS",73 if number%2 else 66)
			s.hire(role,speaker,.7,z+3.005,PI,line,"canteen" if number%2 else "parts",goods)
			s.piece("barrels",s.at(-3.49,z+2.731),1.632,theta)
			s.stack(4.27,z+2.667,theta,3)
		5:
			s.walk(watch,speaker,path,line)
			s.piece("cycle",s.at(-7.38,z+2.2),2.516,side*.351,true)
			s.piece("pallets",s.at(3.147,z+2.143),1.773,theta)
		6:
			s.walk("eye","Surveyor %d"%number,path,"Inspection round in progress. Please clear the broken glass.")
			s.piece("transformer",s.at(3.927,z+2.483),1.268,theta)
			s.hire(role,speaker,1.134,z+2.149,2.366,line,"wire","power")
		7:
			s.vehicle(47,-3.42,z+2.477,1.19)
			s.walk(role,speaker,path,line,"aid")
			if number%3==1:
				s.hire("medic","Triage %d"%number,2.675,z+1.55,2.771,"Out of gauze. Step around the glass, please.")
			s.piece("dispenser",s.at(8.41,z+2.251),1.88,PI+theta,false,true)
		8:
			if z>5. and number%2:
				s.truck("cargo",4.672,z+2.009,PI*.5+theta,.692)
			else:
				s.piece("hauler",s.at(4.672,z+2.168),5.701,PI*.5+theta,true)
			s.stack(-3.715,z+2.44,theta,4)
			s.walk(role,speaker,path,line,goods)
			s.hire(watch,other,-6.085,z+2.077,2.923,second)
		9:
			s.hire(role,speaker,2.457,z+1.455,2.31,line,"","case")
			s.rubble(7.053,z+2.881,2.69,8)
			s.piece("scrap_tiles",s.at(7.,z+2.012),3.56,theta)
			s.piece("cans",s.at(-3.172,z+1.791),1.351,theta)
		10:
			s.walk(watch,speaker,path,line)
			s.stack(.634,z+2.277,theta,1)
			s.walk("dog",dog,[Vector2(6.847,z+2.),Vector2(2.376,z+1.293)],"A collar made of electrical wire. No tag.")
		_:
			s.walk(role,speaker,path,line,"food")
			s.piece("pallets",s.at(-2.052,z+2.136),1.528,theta)
			s.hire("porter-pecos-1",other,6.335,z+1.925,-2.767,second,"lunch","food")
			s.desk(6.465,z+.878,PI,"TIN  KITCHEN",68)


# A rear lot is reserved only where there is room for its full diameter.
# A cut bank needs no foundation. The other structures require level feet.
static func yard(s,district: String,z: float,n: int,room: bool) -> void:
	var side := 1. if n&64 else -1.
	var along := 8.77*side
	var yaw: float = s.rng.randf_range(-.318,.318)
	s.dust.gather(s,along,z+2.39,2.816,31)
	if n%5==1:
		s.piece("lamp_%d"%(5+(n>>7)%4),s.at(along,z+3.67)-Vector3.UP*.562,6.43,PI+yaw,false,true)
	elif n%5==2:
		s.piece("wire",s.at(along,z+3.77),2.58,yaw)
	elif n%5==4:
		s.piece("palisade",s.at(along,z+3.894),3.192,yaw)
	if not room:
		if n%3:
			s.piece("scree_%02d"%(1+(n>>3)%8),s.at(-along,z+3.377)-Vector3.UP*.135,1.546,yaw)
		return
	var center: Vector3 = s.at(0.,16.75)
	var rise := 0.
	for x: float in [-3.3,3.3]:
		for dz: float in [-3.,3.]:
			rise = maxf(rise,absf(s.at(x,16.75+dz).y-center.y))
	var pattern := (n>>9)%8
	if rise>1.43:
		pattern = 0
	match pattern:
		0:
			s.rubble(-.257,16.43,5.24,21,true)
			s.piece("slabs_east",center-Vector3.UP*.55,7.64,1.11+yaw)
			s.piece("railing",s.at(4.896,13.321),3.861,yaw)
		1:
			s.piece("shelter",center-Vector3.UP*.578,9.942,PI+yaw,true)
			s.piece("separator",s.at(-5.246,12.51),3.745,yaw)
			s.rubble(4.77,12.947,2.88,9)
		2:
			s.piece("lookout",center-Vector3.UP*.586,9.351,PI+yaw,true,true)
			s.rail(Vector2(-4.416,15.891),Vector2(-1.63,12.658),true,1.14)
			s.piece("cistern",s.at(3.91,15.793)-Vector3.UP*.294,3.531,yaw,true,true)
			s.piece("barrels",s.at(-1.636,12.249),1.488,yaw)
		3:
			s.piece("crawler",center-Vector3.UP*.281,6.586,PI*.5+yaw,true)
			s.piece("transformer",s.at(-5.217,16.488),1.626,yaw)
			s.rubble(3.628,13.402,2.067,11)
		4:
			s.piece("outfitter",center-Vector3.UP*.343,7.321,PI+yaw,true)
			s.piece("scrap_tiles",s.at(-3.926,12.041),4.072,yaw)
			s.piece("skip",s.at(4.45,14.671),2.718,.71,true)
			s.stack(2.423,12.96,.194,2)
		5:
			s.piece("canopy",center-Vector3.UP*.26,7.033,1.57+yaw)
			s.vehicle(44,0.,16.247,.883)
			s.piece("oil_drums",s.at(4.461,14.643),1.763,yaw)
			s.piece("stockade",s.at(-4.943,13.038),3.413,-.647)
		6:
			s.piece("slabs_west",s.at(1.848,16.78)-Vector3.UP*.523,8.39,yaw)
			s.rubble(-3.68,15.044,3.141,16,true)
			s.piece("roadster",s.at(.381,13.046)-Vector3.UP*.325,4.64,.218,true)
		_:
			if district in ["waco","austin"]:
				s.piece("cistern",s.at(3.76,16.52)-Vector3.UP*.483,5.462,.433,true,true)
				s.Stock.place(s.body,57,s.at(-1.554,16.24),yaw,13.32,312.)
				s.rail(Vector2(-4.69,14.568),Vector2(5.211,12.171))
			else:
				s.piece("drygoods",center-Vector3.UP*.717,10.954,PI+yaw,true)
				s.rubble(4.513,12.034,2.166,9)
				s.stack(-4.831,12.516,-.176,2)
