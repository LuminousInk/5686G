extends RefCounted

# The atlas origin remains downtown San Antonio. Only the simulation origin moves.
const SCALE := 28.95216
const DATUM := 220.0
const RELIEF := 9.0
const STEP := 8
const WATER_Y := -4.6
var hills := FastNoiseLite.new()
var horizon: Image
var route_nodes := {}
var foundations := {}
var driveway_cuts := {}
var pullouts: Array = []
var grid := FileAccess.get_file_as_bytes("res://world/texas.bin")
var depot: Vector3
var urban: Dictionary
const Congress = preload("res://world/south/congress_grade.gd")
var austin := false
var crossing := false
const AntoneDispatch = preload("res://world/south/antone/dispatch.gd")
var Antone = AntoneDispatch.grade_for(AntoneDispatch.Gate.FALLBACK)
var antone_generation := AntoneDispatch.Gate.FALLBACK
var antone := false
var blasts := {}
# Courtyard foundations and half-widths in depot-relative metres.
const PADS := [
	Vector4(8,3308,42,34),Vector4(-771,7538,31,34),
	Vector4(-972,7363,25,54),Vector4(-2614,-5959,81,59),
	# Nuk-ee’s north bank, pump court, lane transitions, service bays, store and arena.
	Vector4(-577.5,-3638.5,36.5,13.5),
	Vector4(-613.04,-3555.23,21.57,34.6),
	Vector4(-652.475,-3581.88,22.045,8.45),
	Vector4(-657.71,-3569.33,10.93,0.65),
	Vector4(-626.185,-3506.16,1.765,2.89),
	Vector4(-649.995,-3536.05,0.625,2.66),
	Vector4(-642.67,-3531.16,4.39,0.64),
	Vector4(-608.185,-3499.78,9.335,0.65),
	Vector4(-628.505,-3541.715,20.545,5.985),
	Vector4(-634.92,-3543.59,11.56,10.12),
	Vector4(-646.11,-3532.75,0.63,0.63),
	Vector4(-636.67,-3608.185,41.67,17.815),
	Vector4(-564.33,-3544.155,28.33,57.155)]
const LEVELS := [-7.,-4.5,-7.,-12.5,5.9,2.01,0.61,0.89,0.11,-1.86,-0.8,0.53,1.5,0.93,0.61,1.12,1.05]
var crossings: Array[Vector3] = []


func _init(plan: Dictionary) -> void:
	var path := preload("res://content_path.gd").file("zones/city_atlas.json")
	urban = JSON.parse_string(FileAccess.get_file_as_string(path))
	austin = preload("res://world/south/austin_stock.gd").ready()
	if austin:
		crossing = preload("res://world/south/crossing_stock.gd").ready()
		urban.austin.roads.append_array(Congress.STREETS)
	antone_generation = AntoneDispatch.select(austin)
	Antone = AntoneDispatch.grade_for(antone_generation)
	antone = antone_generation != AntoneDispatch.Gate.FALLBACK
	if antone:
		urban.antone.radiant = true
		urban.antone.roads.append_array(Antone.STREETS)
		urban.antone.impacts.append_array(Antone.IMPACTS)
	for city in urban.values():
		for hit in city.impacts:
			var bin := Vector2i(floori(hit[0]/256.),floori(hit[1]/256.))
			for i in range(-1,2):
				for j in range(-1,2):
					var key := bin+Vector2i(i,j)
					if not blasts.has(key):
						blasts[key] = []
					blasts[key].append(Vector3(hit[0],hit[1],hit[2]))
	hills.seed = 1836
	hills.noise_type = FastNoiseLite.TYPE_PERLIN
	hills.frequency = .0024
	hills.fractal_type = FastNoiseLite.FRACTAL_NONE
	depot = Vector3(plan.yard_origin[0],0,plan.yard_origin[1])
	for station in plan.stations:
		if station.type not in ["bridge","scrapyard"]:
			continue
		for p in plan.i35:
			if p[1]==-station.north:
				crossings.append(Vector3(p[0],land(p[0],p[1]),p[1]))
				break


# Bilinear lookup on the same signed 32 m grid as the offline atlas.
func sample(x: float, z: float) -> float:
	var col := clampf((x+7168)/32,0,447.99999)
	var row := clampf((z+18432)/32,0,703.99999)
	var i := (int(row)*449+int(col))*2
	var u := col-floorf(col)
	var top := lerpf(grid.decode_s16(i),grid.decode_s16(i+2),u)
	var bottom := lerpf(grid.decode_s16(i+898),grid.decode_s16(i+900),u)
	return (lerpf(top,bottom,row-floorf(row))-DATUM)/SCALE


# Terrain is generated independently of all lane and rail geometry.
func land(x: float, z: float) -> float:
	var radius := maxf(absf(x-depot.x),absf(z-depot.z))
	if radius<116:
		return 0.0
	var h := sample(x,z)*RELIEF+hill_offset(x,z)
	return h*smoothstep(116,370,radius)


func hill_offset(x: float, z: float) -> float:
	var broad := hills.get_noise_2d(x,z)
	var fold := hills.get_noise_2d(x*1.85+813,z*1.85)
	var ridge := smoothstep(.05,.62,absf(fold))
	# The fault belt opens into gently rolling Blackland Prairie toward Dallas.
	var prairie := smoothstep(6200,10800,-z)
	return (38.0*broad+11.0*ridge-3.3)*lerpf(1.0,.42,prairie)


# Outer rings sample the same broad relief as the streamed terrain. Keep
# the original 32 m survey separate so the 64 m folds never blur its ridges.
# Cache once per profile, including trips back through the depot.
func horizon_offsets() -> Image:
	if horizon:
		return horizon
	var offsets := PackedFloat32Array()
	offsets.resize(225*353)
	for row in 353:
		var z := row*64-18432
		for col in 225:
			var x := col*64-7168
			var offset := hill_offset(x,z)
			if maxf(absf(x-depot.x),absf(z-depot.z))<370.:
				offset = land(x,z)-sample(x,z)*RELIEF
			offsets[row*225+col] = offset
	horizon = Image.create_from_data(225,353,false,Image.FORMAT_RF,offsets.to_byte_array())
	horizon.convert(Image.FORMAT_RH)
	return horizon


# Offset along the old river and half-length of each remaining spring-fed pool.
func pools(river: Vector3) -> Array[Vector2]:
	if river.z < -6000:
		return [Vector2(-156,91),Vector2(207,64)]
	return [Vector2(103,41)]


# Level only the small construction pads before the terrain lattice is cached.
# Keep the approach beyond the apron, the pavement and the rail bed untouched.
func prepare_pads(stops:Array) -> void:
	for site in stops:
		if site.kind=="board":
			continue
		pullouts.append(site)
		var center := Vector2(site.x,site.z)
		var level := grade(center.x,center.y)
		var grid := Vector2i((center/STEP).round())
		for i in range(-3,4):
			for j in range(-3,4):
				var at := (grid+Vector2i(i,j))*STEP
				var offset := (Vector2(at)-center).rotated(site.yaw).abs()
				var fade := smoothstep(14,21,offset.x)
				fade = maxf(fade,smoothstep(11.5,15.5,offset.y))
				if fade<1:
					foundations[at] = lerpf(level,ground(at.x,at.y),fade)
		ease_driveway(center,grid,site.yaw)
	route_nodes.clear()


# A rotated driveway can put the high corners of a saddle on Jolt's
# diagonal. Ease both ends only if the ridge exceeds a walking step and
# both are on the flare. Keep the forecourt, planner and anchors fixed.
func ease_driveway(center: Vector2, grid: Vector2i, yaw: float) -> void:
	var flare := Rect2(-22,10,44,13)
	var delta := Vector2i.ONE*STEP
	for i in range(-4,4):
		for j in range(-4,4):
			var a := (grid+Vector2i(i,j))*STEP
			var b := a+delta
			if not flare.has_point((Vector2(a)-center).rotated(yaw)) or not flare.has_point((Vector2(b)-center).rotated(yaw)):
				continue
			var bend := .5*(ground(a.x,a.y)+ground(b.x,b.y)-ground(a.x,b.y)-ground(b.x,a.y))
			if bend>.35:
				var cut := minf(bend-.16,.36)
				driveway_cuts[a] = maxf(driveway_cuts.get(a,0.),cut)
				driveway_cuts[b] = maxf(driveway_cuts.get(b,0.),cut)


func ground(x: float, z: float) -> float:
	var node := Vector2i(x,z)
	if foundations.has(node) and x==node.x and z==node.y:
		return foundations[node]
	var h := land(x,z)
	var at := Vector2(x-depot.x,z-depot.z)
	if antone and at.y>6856. and at.y<7776. and at.x> -1376. and at.x< -416.:
		h = Antone.ground(at,h)
	var key := Vector2i((at/256.).floor())
	if blasts.has(key):
		for hit in blasts[key]:
			var u: float = at.distance_to(Vector2(hit.x,hit.y))/hit.z
			if u<1.24:
				var rim := smoothstep(.60,.94,u)*(1.-smoothstep(.94,1.24,u))
				h += hit.z*(.106*rim-.29*(1.-smoothstep(.16,.9,u)))
	var river := crossings[0] if z > -6000 else crossings[1]
	var dx := absf(x-river.x)
	if dx<440 and absf(z-river.z)<175:
		var d := absf(z-channel(x,river))
		var gravel := hills.get_noise_2d(x*9,z*9)
		var bank := lerpf(river.y-3.8,river.y-.45,smoothstep(3,38,d))+gravel*.61
		# The wider Brazos retains more water in its bends than the San Marcos.
		var half_width := 25.0 if river == crossings[1] else 15.0
		for pool in pools(river):
			var u := (x-river.x-pool.x)/pool.y
			var v := (z-channel(x,river)-gravel*5)/half_width
			bank -= 2.35*(1.-smoothstep(.12,1.,u*u+v*v))
		var blend := maxf(smoothstep(38,115,d),smoothstep(315,440,dx))
		h = lerpf(bank,h,blend)
	for i in PADS.size():
		var pad: Vector4 = PADS[i]
		if absf(at.y-pad.y)>pad.w+37.:
			continue
		var d := Vector2(maxf(0.,absf(at.x-pad.x)-pad.z),maxf(0.,absf(at.y-pad.y)-pad.w))
		h = lerpf(LEVELS[i],h,smoothstep(0.,36.,d.length()))
	if austin and at.y>=3200. and at.y<3616. and at.x>-148. and at.x<96.:
		return Congress.ground(at,h,crossing)
	return h


# Cache only the lattice nodes queried by routes.
func node_height(x: int, z: int, lattice: Dictionary) -> float:
	var key := Vector2i(x,z)
	if not lattice.has(key):
		lattice[key] = ground(x,z)
	return lattice[key]


# The yard has its own floor. Keep the buried terrain below it without
# lowering the road, railway or settlement datum used by grade().
func terrain_node(x: int, z: int, cached := false) -> float:
	var radius := maxf(absf(x-depot.x),absf(z-depot.z))
	if radius<116.:
		var apron := lerpf(-.27,-.035,smoothstep(72.,88.,radius))*(1.-smoothstep(88.,116.,radius))
		# The cutout mast and salvage stand on the original low bench, past
		# the northeast edge of the baked floor. Ease back to the apron
		# over two lattice intervals, clear of the railway and access road.
		var edge := (Vector2(x-depot.x,z-depot.z)-Vector2(92,-92)).abs()-Vector2(12,12)
		var distance := edge.max(Vector2.ZERO).length()
		return lerpf(-.27,apron,smoothstep(0.,2.*STEP,distance)) if distance<2.*STEP else apron
	var h := node_height(x,z,route_nodes) if cached else ground(x,z)
	return h-driveway_cuts.get(Vector2i(x,z),0.)


# A gravel toe must tuck beneath both triangles. The road planner splits
# NE-SW, Jolt NW-SE. On a saddle the two planes can differ by decimetres.
func verge_floor(x: float, z: float) -> float:
	var u := floori(x/STEP)*STEP
	var v := floori(z/STEP)*STEP
	var fx := (x-u)/STEP
	var fz := (z-v)/STEP
	var nw := terrain_node(u,v,true)
	var ne := terrain_node(u+STEP,v,true)
	var sw := terrain_node(u,v+STEP,true)
	var se := terrain_node(u+STEP,v+STEP,true)
	# Each diagonal assigns a different weight to the opposite corner.
	var saddle := nw+se-ne-sw
	var weight := minf(fx,fz) if saddle<0. else maxf(fx+fz-1.,0.)
	return nw+(ne-nw)*fx+(sw-nw)*fz+saddle*weight


# Sector workers pass a private cache. Terrain inputs are immutable after setup.
func grade(x: float, z: float, lattice: Dictionary = route_nodes) -> float:
	var u := floori(x/STEP)*STEP
	var v := floori(z/STEP)*STEP
	var fx := (x-u)/STEP
	var fz := (z-v)/STEP
	var east := node_height(u+STEP,v,lattice)
	var south := node_height(u,v+STEP,lattice)
	if fx+fz<=1:
		return node_height(u,v,lattice)*(1-fx-fz)+east*fx+south*fz
	return node_height(u+STEP,v+STEP,lattice)*(fx+fz-1)+east*(1-fz)+south*(1-fx)


func deck(x: float, z: float, lattice: Dictionary = route_nodes) -> float:
	var h := grade(x,z,lattice)
	# Only the structure spans the cut. Blend the approaches above the banks.
	for river in crossings:
		var d := absf(z-river.z)
		var dx := absf(x-river.x)
		if dx>440 or d>175:
			continue
		d = absf(z-lerpf(river.z,channel(x,river),smoothstep(42,160,dx)))
		if d<115:
			return maxf(h,lerpf(river.y,h,maxf(smoothstep(71,115,d),smoothstep(315,440,dx))))
	return h


# Local bridge cuts taper into the source relief beyond the crossing.
func channel(x: float, origin: Vector3) -> float:
	var dx := x-origin.x
	return origin.z+sin(dx*.014)*42.0+sin(dx*.039)*7.0
