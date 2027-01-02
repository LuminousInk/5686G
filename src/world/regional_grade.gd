extends RefCounted

# Terrain3D's 16 x 16 quads make a 17 x 17 Jolt height field. In Godot
# 4.6.3 Jolt stores two-by-two blocks using 255 bins over the range of
# three-by-three vertices. A 4.8 m span gives <9.42 mm half a bin. The
# remaining margin covers the field's 16-bit range and float round-off.
const SPAN := 4.8
const FIELD := 128
const BLOCK := 16
const STEP := 8


static func aligned(p: Vector2i, origin: Vector2i, size: int) -> Vector2i:
	return p-Vector2i(posmod(p.x-origin.x,size),posmod(p.y-origin.y,size))


# Include both fields for vertices on a shared edge, four at a corner.
static func fields(offsets: Dictionary, origin: Vector2i) -> Dictionary:
	var result := {}
	for p: Vector2i in offsets:
		var a := aligned(p,origin,FIELD)
		result[a] = true
		if p.x==a.x:
			result[a-Vector2i(FIELD,0)] = true
		if p.y==a.y:
			result[a-Vector2i(0,FIELD)] = true
		if p==a:
			result[a-Vector2i.ONE*FIELD] = true
	return result


# Never alter the 3 x 3 samples of a steep pre-existing block. In a
# mixed field also preserve its exact minimum and maximum, so Jolt's
# first (field-wide) quantization cannot change those original faces.
static func fit(profile, offsets: Dictionary) -> void:
	var origin := Vector2i(profile.depot.x,profile.depot.z)
	var base := {}
	var blocks := []
	var pinned := {}
	for start: Vector2i in fields(offsets,origin):
		var lo := INF
		var hi := -INF
		for z in range(start.y,start.y+FIELD+1,STEP):
			for x in range(start.x,start.x+FIELD+1,STEP):
				var p := Vector2i(x,z)
				var h: float = profile.land(x,z)
				base[p] = h
				lo = minf(lo,h)
				hi = maxf(hi,h)
		var mixed := false
		for z in range(start.y,start.y+FIELD,BLOCK):
			for x in range(start.x,start.x+FIELD,BLOCK):
				var block := [] as Array[Vector2i]
				var low := INF
				var high := -INF
				var touched := false
				for j in 3:
					for i in 3:
						var p := Vector2i(x+i*STEP,z+j*STEP)
						block.append(p)
						low = minf(low,base[p])
						high = maxf(high,base[p])
						touched = touched or offsets.has(p)
				if high-low>SPAN:
					mixed = true
					if touched:
						for p in block:
							pinned[p] = true
				elif touched:
					blocks.append(block)
		if mixed:
			for z in range(start.y,start.y+FIELD+1,STEP):
				for x in range(start.x,start.x+FIELD+1,STEP):
					var p := Vector2i(x,z)
					if offsets.has(p):
						if base[p]==lo:
							pinned[p] = true
						offsets[p] = minf(offsets[p],hi-base[p])
	# Hold a full cell around steep blocks. Neither diagonal of a
	# changed cell may borrow a vertex from the old sharp face.
	# Ease in across the following two rings without extending support.
	var edge := {}
	for p: Vector2i in pinned:
		for j in range(-3,4):
			for i in range(-3,4):
				var q := p+Vector2i(i,j)*STEP
				var fade := smoothstep(1.,4.,maxi(absi(i),absi(j)))
				edge[q] = minf(edge.get(q,1.),fade)
	var raw := offsets.duplicate()
	for p: Vector2i in offsets:
		var sum := 0.
		for j in range(-1,2):
			for i in range(-1,2):
				var q := p+Vector2i(i,j)*STEP
				sum += raw.get(q,0.)*edge.get(q,1.)*(2-absi(i))*(2-absi(j))
		offsets[p] = minf(raw[p]*edge.get(p,1.),sum/16.)
	# Shave high points only. A lower neighbour can influence the next
	# block, so repeat to convergence. A failed fit leaves the base intact.
	for sweep in 32:
		var changed := false
		for block: Array[Vector2i] in blocks:
			var low := INF
			for p in block:
				low = minf(low,base[p]+offsets.get(p,0.))
			for p in block:
				if offsets.has(p):
					var cap := maxf(0.,low+SPAN-base[p])
					if offsets[p]>cap:
						offsets[p] = cap
						changed = true
		if not changed:
			for p in offsets.keys():
				if offsets[p]<=0.:
					offsets.erase(p)
			return
	push_error("Regional grade did not converge")
	offsets.clear()
