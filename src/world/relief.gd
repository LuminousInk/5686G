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
var heights := FileAccess.get_file_as_bytes("res://world/beds.bin")
var depot: Vector3
var urban: Dictionary
var blasts := {}
# Courtyard foundations and half-widths in depot-relative metres.
const PADS := [
	Vector4(8,3308,42,34),Vector4(-771,7538,31,34),
	Vector4(-972,7363,25,54),Vector4(-2614,-5959,81,59)]
const LEVELS := [-7.,-4.5,-7.,-12.5]
var crossings: Array[Vector3] = []
var cut_lines := {}


func _init(plan: Dictionary) -> void:
	var path := ContentPath.resolve("zones/city_atlas.json")
	urban = JSON.parse_string(FileAccess.get_file_as_string(path))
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
	# Preserve the two historical crossing indices used by the Waco survey.
	for station in plan.stations:
		if station.type == "river":
			for p in plan.i35:
				if p[1] == -station.north:
					crossings.append(Vector3(p[0],land(p[0],p[1]),p[1]))
	for i in range(1,plan.i35.size()):
		var a: Array = plan.i35[i-1]
		var b: Array = plan.i35[i]
		for row in range(ceili(-a[1]/8.),ceili(-b[1]/8.)):
			var x := lerpf(a[0],b[0],inverse_lerp(a[1],b[1],-row*8.))
			cut_lines[row] = Vector2(x,land(x,-row*8.))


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
	var broad := hills.get_noise_2d(x,z)
	var fold := hills.get_noise_2d(x*1.85+813,z*1.85)
	var ridge := smoothstep(.05,.62,absf(fold))
	# The fault belt opens into gently rolling Blackland Prairie toward Dallas.
	var prairie := smoothstep(6200,10800,-z)
	var h := sample(x,z)*RELIEF+(38.0*broad+11.0*ridge-3.3)*lerpf(1.0,.42,prairie)
	# Preserve plateau tops while breaking the escarpment into limestone benches.
	var ridges := pow(1.-absf(fold),2.) * (1.-absf(hills.get_noise_2d(x*4,z*4)))
	var step_h := (h + ridges*4.) / 5.5
	var bench := (floorf(step_h)+smoothstep(.35,.72,step_h-floorf(step_h)))*5.5
	var arroyo := 1.-smoothstep(.008,.081,absf(fold+.27*broad))
	return (lerpf(h,bench,.74-.49*prairie)-3.6*arroyo)*smoothstep(116,370,radius)


# Offset along the old river and half-length of each remaining spring-fed pool.
func pools(river: Vector3) -> Array[Vector2]:
	if river.z < -6000:
		return [Vector2(0,100),Vector2(-179,63),Vector2(181,57)]
	if river.z > -1900:
		return [Vector2(-24,135),Vector2(176,52)]
	return [Vector2(0,80),Vector2(146,47)]


# Called on lattice vertices by grade(), collision tiles and the route cache.
# Off-grid callers use the same diagonal split as the Jolt height field.
func ground(x: float, z: float) -> float:
	var u := (x-depot.x+4800.)/STEP
	var v := (z-depot.z+7680.)/STEP
	if u<0 or v<0 or u>=1024 or v>=2048 or heights.is_empty():
		return natural(x,z)
	if u!=floorf(u) or v!=floorf(v):
		return grade(x,z)
	return heights.decode_float(4*(int(v)*1024+int(u)))


func natural(x: float, z: float) -> float:
	var h := land(x,z)
	var at := Vector2(x-depot.x,z-depot.z)
	var key := Vector2i((at/256.).floor())
	if blasts.has(key):
		for hit in blasts[key]:
			var u: float = at.distance_to(Vector2(hit.x,hit.y))/hit.z
			if u<1.24:
				var rim := smoothstep(.60,.94,u)*(1.-smoothstep(.94,1.24,u))
				h += hit.z*(.106*rim-.29*(1.-smoothstep(.16,.9,u)))
	var row := roundi(-z/8.)
	if cut_lines.has(row) and at.length()>160.:
		var axis: Vector2 = cut_lines[row]
		var shoulder := smoothstep(10.,26.,absf(x-axis.x))
		h = lerpf(minf(h,axis.y+.25),h,shoulder)
	var river := crossings[2] if z > -1900 else (crossings[0] if z > -6000 else crossings[1])
	var dx := absf(x-river.x)
	if dx<440 and absf(z-river.z)<175:
		var d := absf(z-channel(x,river))
		var gravel := hills.get_noise_2d(x*9,z*9)
		var bank := lerpf(river.y-3.8,river.y-.45,smoothstep(3,38,d))+gravel*.61
		# The wider Brazos retains more water in its bends than the San Marcos.
		var half_width := 22. if river == crossings[1] else (20. if river==crossings[2] else 15.)
		half_width += sin(x*.058+1.7)*3.+gravel*5.
		for pool in pools(river):
			var u := (x-river.x-pool.x)/pool.y
			var v := (z-channel(x,river)-gravel*6.5)/half_width
			bank -= 2.87*(1.-smoothstep(.16,1.,u*u+v*v))
		var blend := maxf(smoothstep(38,115,d),smoothstep(315,440,dx))
		h = lerpf(bank,h,blend)
	for i in PADS.size():
		var pad: Vector4 = PADS[i]
		if absf(at.y-pad.y)>pad.w+37.:
			continue
		var d := Vector2(maxf(0.,absf(at.x-pad.x)-pad.z),maxf(0.,absf(at.y-pad.y)-pad.w))
		h = lerpf(LEVELS[i],h,smoothstep(0.,36.,d.length()))
	return h


# Cache only the lattice nodes queried by routes. Tiles use ground() directly.
func node_height(x: int, z: int, lattice: Dictionary) -> float:
	var key := Vector2i(x,z)
	if not lattice.has(key):
		lattice[key] = ground(x,z)
	return lattice[key]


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


# Follow the COTA gate ellipse. Use metres in the world frame so the same
# footprint can be used by the low roadside scrub and the surface gravel.
static func on_circuit(p: Vector3,margin := 0.) -> bool:
	var d := Vector2(p.x-704.,p.z-3743.)
	if absf(d.x)>93.+margin or absf(d.y)>59.+margin:
		return false
	var q := d/Vector2(81.,49.)
	var distance := absf(q.length()-1.)/maxf(.012,(q.normalized()/Vector2(81.,49.)).length())
	return distance<7.14+margin
