extends RefCounted

# The atlas origin remains downtown San Antonio. Only the simulation origin moves.
const SCALE := 28.95216
const DATUM := 220.0
const RELIEF := 9.0
const STEP := 8
const WATER_Y := -4.6
var hills := FastNoiseLite.new()
var route_nodes := {}
var grid := FileAccess.get_file_as_bytes("res://world/texas.bin")
var depot: Vector3
var crossings: Array[Vector3] = []


func _init(plan: Dictionary) -> void:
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
	var col := clampf((x+2528)/32,0,157.99999)
	var row := clampf((z+14208)/32,0,456.99999)
	var i := (int(row)*159+int(col))*2
	var u := col-floorf(col)
	var top := lerpf(grid.decode_s16(i),grid.decode_s16(i+2),u)
	var bottom := lerpf(grid.decode_s16(i+318),grid.decode_s16(i+320),u)
	return (lerpf(top,bottom,row-floorf(row))-DATUM)/SCALE


# Terrain is generated independently of all lane and rail geometry.
func land(x: float, z: float) -> float:
	var radius := maxf(absf(x-depot.x),absf(z-depot.z))
	if radius<116:
		return 0.0
	var broad := hills.get_noise_2d(x,z)
	var fold := hills.get_noise_2d(x*1.85+813,z*1.85)
	var ridge := smoothstep(.05,.62,absf(fold))
	# The fault belt opens into gently rolling Blackland Prairie toward Dallas.
	var prairie := smoothstep(6200,10800,-z)
	var h := sample(x,z)*RELIEF+(38.0*broad+11.0*ridge-3.3)*lerpf(1.0,.42,prairie)
	# Continuous limestone benches along the outer flanks, with eroded breaks.
	var flank := smoothstep(1650,2200,absf(x))
	var rim := hills.get_noise_2d(x*.77,z*.54)
	var cap := smoothstep(.075,.16,rim+fold*.08)
	h += flank*(62+rim*110+cap*29+fold*9)
	return h*smoothstep(116,370,radius)


# Offset along the old river and half-length of each remaining spring-fed pool.
func pools(river: Vector3) -> Array[Vector2]:
	if river.z < -6000:
		return [Vector2(-156,58),Vector2(207,42)]
	return [Vector2(103,41)]


func ground(x: float, z: float) -> float:
	var h := land(x,z)
	var river := crossings[0] if z > -6000 else crossings[1]
	var dx := absf(x-river.x)
	if dx<440 and absf(z-river.z)<175:
		var d := absf(z-channel(x,river))
		var gravel := hills.get_noise_2d(x*9,z*9)
		var bank := lerpf(river.y-3.8,river.y-.45,smoothstep(3,38,d))+gravel*.61
		# The wider Brazos retains more water in its bends than the San Marcos.
		var half_width := 20.0 if river == crossings[1] else 15.0
		for pool in pools(river):
			var u := (x-river.x-pool.x)/pool.y
			var v := (z-channel(x,river)-gravel*5)/half_width
			bank -= 2.35*(1.-smoothstep(.12,1.,u*u+v*v))
		var blend := maxf(smoothstep(38,115,d),smoothstep(315,440,dx))
		h = lerpf(bank,h,blend)
	return h


# Cache only the lattice nodes queried by routes. Tiles use ground() directly.
func node_height(x: int, z: int) -> float:
	var key := Vector2i(x,z)
	if not route_nodes.has(key):
		route_nodes[key] = ground(x,z)
	return route_nodes[key]


func grade(x: float, z: float) -> float:
	var u := floori(x/STEP)*STEP
	var v := floori(z/STEP)*STEP
	var fx := (x-u)/STEP
	var fz := (z-v)/STEP
	var east := node_height(u+STEP,v)
	var south := node_height(u,v+STEP)
	if fx+fz<=1:
		return node_height(u,v)*(1-fx-fz)+east*fx+south*fz
	return node_height(u+STEP,v+STEP)*(fx+fz-1)+east*(1-fz)+south*(1-fx)


func deck(x: float, z: float) -> float:
	var h := grade(x,z)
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
