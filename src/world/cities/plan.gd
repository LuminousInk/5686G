extends RefCounted

# Depot-relative metres. Clipping bounds keep the playable grid inside the surveyed corridor.
const AREAS := {
	"dfw":Rect2(-3380,-6810,3900,2130),
	"austin":Rect2(-1040,2420,2160,1920),
	"waco":Rect2(-960,-2700,1800,1560),
	"antone":Rect2(-1970,5950,2160,1800)}
const CENTRES := {
	"dfw":[Vector2(-2570,-5890),Vector2(-1040,-6430)],
	"austin":[Vector2(100,3430)],"waco":[Vector2(-92,-1840)],"antone":[Vector2(-915,7150)]}
# Four surviving parcels from the frontage survey carry the downtown skyline.
const CROWNS := {Vector2i(-1003,-6330):133.,Vector2i(-1231,-6438):164.5,
	Vector2i(-1368,-6299):112.,Vector2i(-1119,-6166):105.}
const SLOTS := ["landmark.city_shell","landmark.city_ruin"]
const PRECINCTS = preload("res://world/cities/precincts.gd")
var roads := []
var reserves := []
var profile
var stop_begin := 0


func setup(world) -> void:
	profile = world.relief
	for lane in world.roads:
		# Workers never access the active scene tree.
		roads.append([lane.bins,lane.half+21.])
	for site in world.plan.sectors:
		var radius: int = {"dealey":183,"cota":232,"wattz":210,"robco":146,"stockyards":119,
			"river_walk":120,"mission":118,"fort_hood":139,"capitol":178,"carswell":105}.get(site.id,92)
		reserves.append(Vector3(site.xz[0],site.xz[1],radius))
	stop_begin = reserves.size()
	for stop in world.stops:
		reserves.append(Vector3(stop.x-profile.depot.x,stop.z-profile.depot.z,34.))


func reserved(p: Vector2, include_stops := true) -> bool:
	if profile.antone and p.y>6700. and profile.Antone.reserved(p):
		return true
	for i in range(reserves.size() if include_stops else stop_begin):
		var site: Vector3 = reserves[i]
		if p.distance_squared_to(Vector2(site.x,site.y))<site.z*site.z:
			return true
	var local := p+Vector2(profile.depot.x,profile.depot.z)
	var bin := Vector2i((local/32.).floor())
	for lane in roads:
		for i in range(-1,2):
			for j in range(-1,2):
				var k := bin+Vector2i(i,j)
				if lane[0].has(k):
					for sample in lane[0][k]:
						if local.distance_squared_to(sample)<lane[1]*lane[1]:
							return true
	return false


func generate(id: String, output: Dictionary, focus: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = id.hash()
	var lots := []
	var lattice := {}
	var atlas: Dictionary = profile.urban[id]
	var precincts := PRECINCTS.new()
	precincts.setup(id,atlas)
	for row in atlas.sites:
		var p := Vector2(row[0],row[1])
		if reserved(p,false):
			continue
		var rim := INF
		for crater in atlas.impacts:
			rim = minf(rim,p.distance_to(Vector2(crater[0],crater[1]))-crater[2])
		if rim<22.:
			continue
		var local := p+Vector2(profile.depot.x,profile.depot.z)
		if id=="waco" and absf(local.x-profile.crossings[1].x)<448 and absf(local.y-profile.channel(local.x,profile.crossings[1]))<73:
			continue
		var y: float = profile.grade(local.x,local.y,lattice)-profile.depot.y
		var distance := INF
		for centre in CENTRES[id]:
			distance = minf(distance,p.distance_to(centre))
		var peak := 153 if id=="dfw" else (48 if id=="waco" else 100)
		var height := 7.+rng.randf_range(0,11)+peak*exp(-distance/340.)*rng.randf_range(.28,1.)
		# Low warehouse and Spanish mission precincts retain their sightlines.
		var setback := 1.
		for edge in profile.PADS:
			var d := p.distance_to(Vector2(edge.x,edge.y))
			setback = minf(setback,smoothstep(140.,430.,d))
		height = lerpf(7.+fmod(height,7.),height,setback)
		height = CROWNS.get(Vector2i(p),height)
		var width := rng.randi_range(11,14) if id=="dfw" else rng.randi_range(13,16)
		var depth := rng.randi_range(10,12) if id=="dfw" else rng.randi_range(11,15)
		var size := Vector3(width,snappedf(height,3.5),depth)
		lots.append([Vector2i(p),Vector3(p.x,y,p.y),size,rng.randi(),false,deg_to_rad(row[2]),rim,false])
	# Bias destruction towards impact sites, with scattered surviving buildings.
	lots.sort_custom(func(a,b): return a[6]<b[6])
	lots.resize(lots.size()-lots.size()%10)
	for i in lots.size():
		lots[i][7] = id=="dfw" and i<lots.size()*7/10
		lots[i][6] = minf(lots[i][6],210.)+rng.randf_range(0,460)
	lots.sort_custom(func(a,b): return a[6]<b[6])
	# Displace only affected sites, after sorting. A new road stop must not
	# reroll an entire skyline or flip surviving tower and ruined lots.
	var parcels := {}
	for lot in lots:
		index_site(parcels,Vector2(lot[0]))
	for lot in lots:
		var point := Vector2(lot[0])
		if overlaps_stop(point):
			relocate(id,lot,parcels,lattice,precincts)
	var tiles := {}
	for i in lots.size():
		var lot: Array = lots[i]
		lot[4] = i<lots.size()*7/10
		precincts.zone_lot(lot)
		if not CROWNS.has(lot[0]):
			var size: Vector3 = lot[2]
			match lot[8]:
				"market":
					size.y = minf(size.y,10.5+3.5*(lot[3]%3))
				"freight":
					size.y = minf(size.y,7.+3.5*(lot[3]%2))
				"exchange":
					size.y = minf(size.y,21.+3.5*(lot[3]%5))
				"bank":
					if size.y>24.:
						size.y = snappedf(size.y*1.18,3.5)
			# Preserve the view of the dome along Congress. Keep addresses,
			# destruction states and ground plans on the north ridge intact.
			if id=="austin" and profile.austin and lot[0].y<3210:
				var offset := absf(lot[0].x-8.)
				var limit := 7.+3.5*(int(lot[3])%2)
				var clearance := smoothstep(38.,128.,offset)
				size.y = minf(size.y,snappedf(lerpf(limit,size.y,clearance),3.5))
			lot[2] = size
		var key := Vector2i((Vector2(lot[0])/185.).floor())
		if not tiles.has(key):
			tiles[key] = []
		tiles[key].append(lot)
	# publish() pops the closest district tile first.
	var queue := []
	for key in tiles:
		var at: Vector3 = tiles[key][0][1]
		var dist := focus.distance_squared_to(Vector2(at.x,at.z))
		for damaged in [false,true]:
			queue.append([id,key,damaged,dist])
	queue.sort_custom(func(a,b): return a[3]>b[3])
	output.queue = queue
	output.tiles = tiles
	output.total = lots.size()


func overlaps_stop(p: Vector2) -> bool:
	for i in range(stop_begin,reserves.size()):
		var site: Vector3 = reserves[i]
		if p.distance_squared_to(Vector2(site.x,site.y))<site.z*site.z:
			return true
	return false


func index_site(index: Dictionary, p: Vector2) -> void:
	var key := Vector2i((p/48.).floor())
	if not index.has(key):
		index[key] = []
	index[key].append(p)


func available(p: Vector2, index: Dictionary, gap: int) -> bool:
	var key := Vector2i((p/48.).floor())
	var nearest := INF
	for i in range(-1,2):
		for j in range(-1,2):
			for other in index.get(key+Vector2i(i,j),[]):
				nearest = minf(nearest,p.distance_squared_to(other))
	return nearest>=gap*gap and nearest<48.*48.


func relocate(id: String, lot: Array, parcels: Dictionary, lattice: Dictionary, precincts) -> void:
	var gap := 19 if id=="dfw" else 22
	var bounds: Rect2 = AREAS[id].grow(-16.)
	var origin := Vector2(lot[0])
	# Search outwards from the former address. Require a neighbour so an
	# isolated meadow cannot acquire a stray warehouse or office tower.
	for ring in range(2,49):
		var n := ring*6
		for j in n:
			var delta := Vector2.from_angle(lot[5]+float(j)*TAU/n)*float(ring*11)
			var p := (origin+delta).round()
			if not bounds.has_point(p) or not available(p,parcels,gap):
				continue
			if reserved(p) or not precincts.buildable(p):
				continue
			var local := p+Vector2(profile.depot.x,profile.depot.z)
			if id=="waco" and absf(local.x-profile.crossings[1].x)<448 and absf(local.y-profile.channel(local.x,profile.crossings[1]))<73:
				continue
			var clear := true
			for crater in profile.urban[id].impacts:
				if p.distance_to(Vector2(crater[0],crater[1]))<crater[2]+22:
					clear = false
					break
			if clear:
				lot[0] = Vector2i(p)
				lot[1] = Vector3(p.x,profile.grade(local.x,local.y,lattice)-profile.depot.y,p.y)
				index_site(parcels,p)
				return
	push_error("No safe frontage for %s at %s"%[id,origin])
