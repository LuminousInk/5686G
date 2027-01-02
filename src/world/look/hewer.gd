extends RefCounted
# The stones beside the road (world/escarpments.gd) are cut with a few large flat faces. This cuts those same stones
# finer, on a worker: edges worn round, sides broken up, beds standing out. No corner leaves the shell that cars and people
# already bump into by more than STRAY, so what you see is still what you hit.
const SIDES := [[6,42],[11,143]]	# spokes, and faces for a whole stone: a block, a bluff
const STRAY := .4
var task := -1
var points := PackedVector3Array()
var tints := PackedColorArray()
var coarse := 1.
var out_points := PackedVector3Array()
var out_normals := PackedVector3Array()
var out_tints := PackedColorArray()
var out_faces := PackedInt32Array()
var furthest := 0.
var odd := 0	# faces that fit no stone: kept as they were
var lumps := FastNoiseLite.new()


func _init(source: Mesh, rough := 1.) -> void:
	from_ = source
	coarse = rough
var from_: Mesh
var made: ArrayMesh


# Everything the worker needs from the stones as they are.
func read() -> void:
	var rows := from_.surface_get_arrays(0)
	points = rows[Mesh.ARRAY_VERTEX]
	tints = rows[Mesh.ARRAY_COLOR]
	var order = rows[Mesh.ARRAY_INDEX]
	if order is PackedInt32Array and not order.is_empty():
		var p := PackedVector3Array()
		var t := PackedColorArray()
		for i: int in order:
			p.append(points[i])
			t.append(tints[i])
		points = p
		tints = t
	lumps.noise_type = FastNoiseLite.TYPE_SIMPLEX
	lumps.frequency = 1.
	lumps.fractal_octaves = 2


func work() -> void:
	read()
	var total := points.size()/3
	var from := 0
	while from<total:
		var size := 1
		for kind: Array in SIDES:
			if fan(from+kind[1]-kind[0],kind[0],total):
				size = kind[1]
				break
		if size==1:
			odd += 1
		stone(from,size)
		from += size
	made = mesh()


# A stone ends in a cap: as many faces as it has spokes, all meeting in one point.
func fan(from: int, spokes: int, total: int) -> bool:
	if from+spokes>total:
		return false
	for i in range(1,spokes):
		if points[(from+i)*3+2]!=points[from*3+2]:
			return false
	return true


func stone(from: int, size: int) -> void:
	var p := PackedVector3Array()
	var t := PackedColorArray()
	var known := {}
	var faces := PackedInt32Array()
	var box := AABB(points[from*3],Vector3.ZERO)
	for i in range(from*3,(from+size)*3):
		var v := points[i]
		if not known.has(v):
			known[v] = p.size()
			p.append(v)
			t.append(tints[i])
			box = box.expand(v)
		faces.append(known[v])
	var r := maxf(box.size.x,box.size.z)*.5
	if size>1:
		var bluff := size==143
		var longest := r*(.24 if bluff else .55)*coarse
		for turn in 4:
			var cut := split(p,t,faces,longest)
			if cut.is_empty():
				break
			faces = cut
		var flat := p.duplicate()
		soften(p,faces,.55)
		soften(p,faces,.35)
		wear(p,box,r,bluff)
		for i in p.size():
			p[i] = flat[i]+(p[i]-flat[i]).limit_length(minf(STRAY,r*.2))
			furthest = maxf(furthest,p[i].distance_to(flat[i]))
	# Light runs over the worn edges: each corner takes the faces round it, the large ones most.
	var n := PackedVector3Array()
	n.resize(p.size())
	for i in range(0,faces.size(),3):
		var facing := (p[faces[i+2]]-p[faces[i]]).cross(p[faces[i+1]]-p[faces[i]])
		for k in 3:
			n[faces[i+k]] += facing
	var start := out_points.size()
	out_points.append_array(p)
	out_tints.append_array(t)
	for v in n:
		out_normals.append(v.normalized() if v.length_squared()>1e-12 else Vector3.UP)
	for i in faces:
		out_faces.append(start+i)


func split(p: PackedVector3Array, t: PackedColorArray, faces: PackedInt32Array, longest: float) -> PackedInt32Array:
	var middles := {}
	var cut := PackedInt32Array()
	var any := false
	for i in range(0,faces.size(),3):
		var a := [faces[i],faces[i+1],faces[i+2]]
		var m := [-1,-1,-1]
		var count := 0
		for k in 3:
			var x: int = a[k]
			var y: int = a[(k+1)%3]
			if p[x].distance_to(p[y])<=longest:
				continue
			var key := Vector2i(mini(x,y),maxi(x,y))
			if not middles.has(key):
				middles[key] = p.size()
				p.append((p[x]+p[y])*.5)
				t.append(t[x].lerp(t[y],.5))
			m[k] = middles[key]
			count += 1
		any = any or count>0
		if count==0:
			cut.append_array(a)
		elif count==3:
			cut.append_array([a[0],m[0],m[2],m[0],a[1],m[1],m[2],m[1],a[2],m[0],m[1],m[2]])
		else:
			# Turn the face so that its first edge is cut, and with two cuts its last edge is not.
			var k := 0
			while m[k]<0 or count==2 and m[(k+2)%3]>=0:
				k += 1
			var x: int = a[k]
			var y: int = a[(k+1)%3]
			var z: int = a[(k+2)%3]
			if count==1:
				cut.append_array([x,m[k],z,m[k],y,z])
			else:
				var far: int = m[(k+1)%3]
				cut.append_array([m[k],y,far,x,m[k],far,x,far,z])
	return cut if any else PackedInt32Array()


func soften(p: PackedVector3Array, faces: PackedInt32Array, share: float) -> void:
	var sum := PackedVector3Array()
	var count := PackedInt32Array()
	sum.resize(p.size())
	count.resize(p.size())
	for i in range(0,faces.size(),3):
		for k in 3:
			var a := faces[i+k]
			var b := faces[i+(k+1)%3]
			sum[a] += p[b]
			sum[b] += p[a]
			count[a] += 1
			count[b] += 1
	for i in p.size():
		if count[i]>0:
			p[i] = p[i].lerp(sum[i]/count[i],share)


func wear(p: PackedVector3Array, box: AABB, r: float, bluff: bool) -> void:
	var centre := box.get_center()
	var much := minf(r*(.045 if bluff else .10),.55)
	for i in p.size():
		var v := p[i]
		var out := Vector3(v.x-centre.x,0,v.z-centre.z)
		var edge := clampf(out.length()/(r*.5),0.,1.)
		out = out.normalized()
		var q := (v-centre)/r*(3.4 if bluff else 2.1)+centre*.37
		var push := lumps.get_noise_3dv(q)
		# Beds: whole bands stand out or weather back together.
		push = push*.75+lumps.get_noise_2d(v.y*(1.5 if bluff else 3.)/maxf(minf(r,4.),.8),centre.x)*.6
		p[i] = v+out*push*much*edge*1.6+Vector3.UP*lumps.get_noise_3dv(q*1.3+Vector3(9,4,7))*much*.45


func mesh() -> ArrayMesh:
	var rows := []
	rows.resize(Mesh.ARRAY_MAX)
	rows[Mesh.ARRAY_VERTEX] = out_points
	rows[Mesh.ARRAY_NORMAL] = out_normals
	rows[Mesh.ARRAY_COLOR] = out_tints
	rows[Mesh.ARRAY_INDEX] = out_faces
	var cut := ArrayMesh.new()
	cut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rows)
	return cut


# The small chips share one little spike of eight faces.
func chip() -> ArrayMesh:
	read()
	stone(0,points.size()/3)
	return mesh()
