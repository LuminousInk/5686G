class_name BuildBevel
extends RefCounted

# Takes the knife edge off a block. The six faces are drawn a little short and the
# gaps between them closed with slivers that borrow the faces' own corners, so the
# light rolls round every edge and not one vertex is added.
const ALONG := [-1,1,1,-1]
const ACROSS := [-1,-1,1,1]


static func wanted() -> bool:
	return not Picture.simple() and int(GameSettings.value("quality"))>0


# How much to cut. Nothing off thin boards, wires or small fittings.
static func cut(size: Vector3) -> float:
	var thin: float = size[size.min_axis_index()]
	if thin<.06 or size[size.max_axis_index()]<.25:
		return 0.0
	return clampf(thin*.13,.008,.034)


# faces holds, for each axis, [u axis, v axis, 1 or -1 for a turned v]. The corners
# were added axis by axis, the positive side first, as BuildKit.face() lays them.
static func close(c, first: int, faces: Array) -> void:
	# Which vertex each face has at each corner of the block.
	var at := PackedInt32Array()
	at.resize(81)
	for axis in 3:
		for half in 2:
			var side := 1-half*2
			for k in 4:
				var mark := Vector3i.ZERO
				mark[axis] = side
				mark[faces[axis][0]] = ALONG[k]
				mark[faces[axis][1]] = ACROSS[k]*side*faces[axis][2]
				at[code(axis,mark)] = first+(axis*2+half)*4+k
	# Twelve edges: one sliver each, between the two faces that meet there.
	for along in 3:
		var a := (along+1)%3
		var b := (along+2)%3
		for sa in [-1,1]:
			for sb in [-1,1]:
				var low := Vector3i.ZERO
				low[a] = sa
				low[b] = sb
				var high := low
				low[along] = -1
				high[along] = 1
				var out: Vector3 = c.nor[at[code(a,low)]]+c.nor[at[code(b,low)]]
				put(c,at[code(a,low)],at[code(a,high)],at[code(b,high)],out)
				put(c,at[code(a,low)],at[code(b,high)],at[code(b,low)],out)
	# Eight corners.
	for x in [-1,1]:
		for y in [-1,1]:
			for z in [-1,1]:
				var mark := Vector3i(x,y,z)
				put(c,at[code(0,mark)],at[code(1,mark)],at[code(2,mark)],c.nor[at[code(0,mark)]]+c.nor[at[code(1,mark)]]+c.nor[at[code(2,mark)]])


static func code(axis: int, mark: Vector3i) -> int:
	return axis*27+(mark.x+1)*9+(mark.y+1)*3+mark.z+1


static func put(c, i: int, j: int, k: int, out: Vector3) -> void:
	var turned: bool = (c.pos[k]-c.pos[i]).cross(c.pos[j]-c.pos[i]).dot(out)>0
	c.order.append(i)
	c.order.append(j if turned else k)
	c.order.append(k if turned else j)
