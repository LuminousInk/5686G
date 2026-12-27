extends SceneTree

# Northing in metres on I-35, fraction of branch length on the spurs.
const SITES := {
	"i35":[
		[430,"board","RIVER WALK   /   SOUTH"],[780,"rocket","Alamo"],
		[1270,"market","PECAN EXCHANGE"],[1810,"board","EDEN   /   KEEP WEST"],
		[2610,"rest","SAN MARCOS SPRINGS"],[3010,"board","RANGERS   /   CAPITOL"],
		[3530,"rocket","Congress"],[4380,"market","LONE STAR SALVAGE"],
		[4980,"board","WATTZ   /   HIRING"],[5540,"rest","CAVERN TRAIL"],
		[6090,"rocket","Salado"],[6660,"board","BONEYARD   /   RAIL FREIGHT"],
		[7040,"market","BELTON BAIT"],[7790,"rest","TEMPLE MAIL RELAY"],
		[8290,"board","BRAZOS   /   CHECKPOINT"],[8750,"rocket","Brazos"],
		[9680,"market","WACO IRON EXCHANGE"],[10100,"board","NUK-EE’S   /   NEXT EXIT"],
		[10530,"rest","COTTON BELT"],[11180,"rocket","Hillsboro"],
		[11600,"board","FORT WORTH   /   WEST"],[12040,"market","LAST CLEAN WATER"],
		[12570,"rest","STORM WATCH"],[13040,"board","DALLAS   /   RAD ZONE"],
		[13550,"rocket","Trinity"]],
	"sh130":[[.12,"board","CIRCUIT   /   RACE DAY"],[.32,"rest","PIT CREW"],
		[.55,"rocket","Blackland"],[.78,"market","TAYLOR PARTS"]],
	"nw":[[.22,"board","STOCKYARDS   /   AUCTION"],[.47,"market","CHISHOLM FEED"],[.76,"rocket","Stockyards"]],
	"chalk":[[.31,"rest","DINOSAUR TRAIL"],[.73,"board","COMANCHE   /   KEEP OUT"]],
	"se":[[.19,"board","POSEIDON   /   NIGHT SHIFT"],[.46,"rocket","Oilfield"],[.77,"rest","PIPELINE CAMP"]],
	"sw":[[.35,"board","CANYON DAM   /   DETOUR"],[.72,"market","GRUENE PRODUCE"]]}
var roads := {}
var stops := []
var land
var sectors

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://../content/zones/i35_corridor.json"))
	sectors = JSON.parse_string(FileAccess.get_file_as_string("res://../content/zones/sector_index.json")).sectors
	land = preload("res://world/relief.gd").new(data)
	for road in SITES.keys()+["access","rail_north","rail_south"]:
		var lane = preload("res://world/highway.gd").new()
		lane.build(data[road],16 if road=="i35" else 10,land)
		roads[road] = lane
	var ok := true
	for road in SITES:
		for site in SITES[road]:
			if not choose(road,site):
				print("Missing ",site)
				ok = false
	for lane in roads.values():
		lane.free()
	if ok:
		var out := FileAccess.open("res://world/waystops.json",FileAccess.WRITE)
		out.store_line(JSON.stringify(stops,"\t"))
		out.close()
		print("Surveyed ",stops.size()," sites")
	quit(0 if ok else 1)

func clear(p:Vector3) -> bool:
	if absf(p.x)>2460 or p.z< -14145 or p.z>350:
		return false
	for lane in roads.values():
		if lane.nearby(p,11.5):
			return false
	for stop in stops:
		if Vector2(p.x-stop.x,p.z-stop.z).length()<186:
			return false
	for row in sectors:
		var d := Vector2(p.x-land.depot.x-row.xz[0],p.z-land.depot.z-row.xz[1])
		if d.length()<(245 if row.id in ["cota","wattz","poseidon","dealey","nukees"] else 144):
			return false
	for river in land.crossings:
		if absf(p.x-river.x)<465 and absf(p.z-land.channel(p.x,river))<115:
			return false
	return true

func choose(road:String,site:Array) -> bool:
	var path:Curve3D = roads[road].curve
	var center:float = path.get_closest_offset(roads[road].at_north(site[0])*Vector3(1,0,1)) if road=="i35" else path.get_baked_length()*site[0]
	var result := {}
	var score := INF
	for shift in range(-210,211,6):
		var at := center+shift
		if at<35 or at>path.get_baked_length()-35:
			continue
		var base := path.sample_baked(at)
		var along := path.sample_baked(at-3).direction_to(path.sample_baked(at+3))
		for side in [1,-1]:
			var back: Vector3 = along.cross(Vector3.UP)*side
			var p: Vector3 = base+back*(roads[road].half+16.)
			if not clear(p):
				continue
			var top := -INF
			var low := INF
			for u in [-9,0,9]:
				for v in [-6,0,6]:
					var q: Vector3 = p+along*u+back*v
					var y:float = land.grade(q.x,q.z)
					top = maxf(top,y)
					low = minf(low,y)
			var change := top-low
			var cost := change+absf(shift)*.001+(.08 if side==1 and stops.size()%2 else 0.)
			if cost<score:
				score = cost
				result = {"route":road,"kind":site[1],"caption":site[2],"x":snappedf(p.x,.01),"z":snappedf(p.z,.01),
					"yaw":snappedf(atan2(-back.x,-back.z),.0001),"rise":snappedf(change,.01)}
	if result.is_empty():
		return false
	stops.append(result)
	return true
