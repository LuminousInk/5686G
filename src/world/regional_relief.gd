extends RefCounted

# Atlas XZ metres, well outside the authored cities and the Temple floor.
# Each surveyed window includes the flat around the foot. The clearance
# witness tests the whole window, including the outer interpolation ring.
const WINDOWS := [
	[Vector2(936,-11704),Vector2(128,192),5.2,31],
	[Vector2(1040,-11296),Vector2(128,184),4.8,47],
	[Vector2(912,-10648),Vector2(80,112),5.6,51],
	[Vector2(320,-5744),Vector2(144,208),12.8,67],
	[Vector2(304,-5264),Vector2(144,192),15.2,73],
	[Vector2(608,-2744),Vector2(152,120),11.4,89],
	[Vector2(448,-2440),Vector2(128,112),9.8,97],
]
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


# Bake sparse offsets once, before any streaming workers start. No extra
# physics surface, no tile-local seeds and no additional resident tiles.
static func bake(profile, stops: Array, admitted: Array) -> Dictionary:
	var offsets := {}
	admitted.clear()
	var step: int = profile.STEP
	for row in WINDOWS:
		var center: Vector2 = row[0]
		var extent: Vector2 = row[1]
		if not clear_window(Rect2(center-extent,extent*2),profile.routes,stops):
			continue
		admitted.append(row)
		var noise := FastNoiseLite.new()
		noise.seed = row[3]
		noise.frequency = .009
		noise.fractal_octaves = 2
		var rng := RandomNumberGenerator.new()
		rng.seed = row[3]
		# Two staggered chains with overlapping feet and a lower foreland.
		for side in [-1,1]:
			for i in range(-2,3):
				var origin := center+Vector2(side*33+rng.randf_range(-12,12),i*56+side*14)
				var high: float = row[2]*rng.randf_range(.72,1.) if side==1 else rng.randf_range(2,4)
				var radii := Vector2(rng.randf_range(43,58),rng.randf_range(50,72))
				var angle := rng.randf_range(-1.1,1.1)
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
	return offsets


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


# Generate masks from the same admitted windows as the lattice. Fade across
# flat ground, never along a contour. Reuse the corridor's texture samples.
static func surface(profile) -> String:
	var code := "vec2 pasture = vec2(0.);\n"
	for row in profile.pastures:
		var p: Vector2 = row[0]-Vector2(profile.depot.x,profile.depot.z)
		var channel := "x" if row[2]<=6 else "y"
		code += """
		{
			vec2 edge = vec2(%f,%f)-abs(pos-vec2(%f,%f));
			pasture.%s = max(pasture.%s,smoothstep(0.,64.,min(edge.x,edge.y)));
		}
		""" % [row[1].x,row[1].y,p.x,p.y,channel,channel]
	return code
