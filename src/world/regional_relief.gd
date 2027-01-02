extends RefCounted

# Atlas XZ metres, well outside the authored cities and the Temple floor.
# Each surveyed window includes the flat around the foot. The clearance
# witness tests the whole window, including the outer interpolation ring.
const Survey = preload("res://world/regional_survey.gd")
const Table = preload("res://world/regional_table.gd")
const WINDOWS := Survey.WINDOWS
const ROUTES := ["i35","sh130","access","rail_south","rail_north","nw","chalk","se","sw"]


# Reject a full window on a route edit. Reserve patrols, shoulders and
# interpolation neighbours in addition to the width of either carriageway.
static func clear_window(box: Rect2, plan: Dictionary, stops: Array) -> bool:
	var apron := box.grow(80)
	for id in ROUTES:
		var points: Array = plan[id]
		for i in range(1,points.size()):
			var a: Array = points[i-1]
			var b: Array = points[i]
			if apron.intersects(Rect2(Vector2(a[0],a[1]),Vector2.ZERO).expand(Vector2(b[0],b[1])),true):
				return false
	for stop in stops:
		if apron.has_point(Vector2(stop.x,stop.z)):
			return false
	return true


# Always admit against live roads and stops. A partial survey must go
# through the original fitter, even if a complete stock table exists.
static func prepare(profile, stops: Array, admitted: Array) -> Dictionary:
	return bake(profile,stops,admitted,Table.read())


# Without a table this remains the independent bake used by the generator
# and by the native geometry checks.
static func bake(profile, stops: Array, admitted: Array, table := PackedByteArray()) -> Dictionary:
	var offsets := {}
	admitted.clear()
	for row in WINDOWS:
		var center: Vector2 = row[0]
		var extent: Vector2 = row[1]
		if not clear_window(Rect2(center-extent,extent*2),profile.routes,stops):
			continue
		admitted.append(row)
	if admitted.is_empty():
		return offsets
	if admitted.size()==WINDOWS.size() and not table.is_empty():
		var fitted := Table.decode(profile,admitted,stops,table)
		if not fitted.is_empty():
			return fitted
	# Each window owns its own temporary field data. Share read-only
	# survey inputs as in travel_tiles, then publish in survey order.
	var parts := []
	parts.resize(admitted.size())
	if OS.get_processor_count()>1:
		var job := WorkerThreadPool.add_group_task(build_window.bind(profile,admitted,parts),parts.size(),4)
		WorkerThreadPool.wait_for_group_task_completion(job)
	else:
		for i in parts.size():
			build_window(i,profile,admitted,parts)
	for part in parts:
		offsets.merge(part)
	return offsets


static func build_window(index: int, profile, rows: Array, parts: Array) -> void:
	var row: Array = rows[index]
	var center: Vector2 = row[0]
	var extent: Vector2 = row[1]
	var step: int = profile.STEP
	var offsets := {}
	var noise := FastNoiseLite.new()
	noise.seed = row[3]
	noise.frequency = .009
	noise.fractal_octaves = 2
	var rng := RandomNumberGenerator.new()
	rng.seed = row[3]
	# Two staggered chains with overlapping feet and a lower foreland.
	var turn := deg_to_rad(row[4])
	for side in [-1,1]:
		for i in range(-2,3):
			var origin := center+Vector2(side*33+rng.randf_range(-12,12),i*56+side*14).rotated(turn)
			var high: float = row[2]*rng.randf_range(.72,1.) if side==1 else rng.randf_range(2,4)
			var radii := Vector2(rng.randf_range(43,58),rng.randf_range(50,72))
			var angle := rng.randf_range(-1.1,1.1)+turn
			for x in range(-96,97,step):
				for z in range(-96,97,step):
					var p := origin.snapped(Vector2.ONE*step)+Vector2(x,z)
					var edge := extent-(p-center).abs()
					if minf(edge.x,edge.y)<=0:
						continue
					var h := rise(p,origin,radii,angle,high,noise)*smoothstep(0,36,minf(edge.x,edge.y))
					if h<=0:
						continue
					var old: float = offsets.get(Vector2i(p),0.)
					offsets[Vector2i(p)] = maxf(old,h)+.22*minf(old,h)
	preload("res://world/regional_grade.gd").fit(profile,offsets)
	parts[index] = offsets


static func rise(p: Vector2, origin: Vector2, radii: Vector2, angle: float, high: float, noise: FastNoiseLite) -> float:
	var warp := Vector2(noise.get_noise_2dv(p),noise.get_noise_2dv(p+Vector2(621,77)))
	var q := (p-origin+17.*warp).rotated(angle)/radii
	var t := maxf(0.,1.-q.length_squared())
	if t==0:
		return 0.
	var u := pow(t,2.4 if high<=4 else 1.7)
	var draw := 1.-smoothstep(.01,.21,absf(noise.get_noise_2dv(p*1.4)))
	var h := high*u*(1.-1.2*draw*u*(1.-u))
	if high>6.:
		var seam := high*.47+.032*(p.x-origin.x)+warp.y*2.
		var broken := smoothstep(.08,.53,noise.get_noise_2dv(p*1.9))
		h += broken*smoothstep(seam-1.,seam+1.,h)*1.5
	return h


# One linear sample for every survey size. Fade to zero inside each
# boundary. Never paint a neighbour by filtering a nonzero edge texel.
const MINIMUM := Vector2(-2560,-14336)
const SIZE := Vector2i(321,929)
const TEXEL := 16


static func mask(profile) -> Image:
	var image := Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_RGB8)
	for row in profile.pastures:
		var center: Vector2 = row[0]
		var half: Vector2 = row[1]
		var a := Vector2i(((center-half-MINIMUM)/TEXEL).ceil())
		var b := Vector2i(((center+half-MINIMUM)/TEXEL).floor())
		for y in range(a.y,b.y+1):
			for x in range(a.x,b.x+1):
				var diff := (MINIMUM+Vector2(x,y)*TEXEL-center).abs()
				var edge := half-diff
				var weight := smoothstep(8.,64.,minf(edge.x,edge.y))
				weight *= 1.-smoothstep(.72,1.14,(diff/half).length())
				var color := Color.BLACK
				color[row[5]] = weight
				image.set_pixel(x,y,color)
	return image


static func surface(profile) -> String:
	var offset := Vector2(profile.depot.x,profile.depot.z)-MINIMUM
	return """
	vec2 pasture_uv = ((pos+vec2(%f,%f))/%f+.5)/vec2(%f,%f);
	vec3 pasture = textureLod(pasture_map,pasture_uv,0.).rgb;
	""" % [offset.x,offset.y,TEXEL,SIZE.x,SIZE.y]
