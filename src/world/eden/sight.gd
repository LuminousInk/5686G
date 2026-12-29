extends RefCounted

# A worker can prepare one complete eye position while the last set is drawn.
# This object owns only immutable placement data and plain CPU buffers.
const Stand = preload("res://world/eden/stand.gd")
const LIMITS := [5.25,14.,28.,66.,298.]
const LEVELS := 5
const STRIDE := 12
var stand: Stand
var hidden := {}
var members: Array[PackedInt32Array] = []
var uploads: Array[PackedFloat32Array] = []
var dirty := PackedInt32Array()
var limits := PackedFloat32Array()
var faces := PackedInt32Array()
var displayed := 0
var triangles := 0
var elapsed := 0


func setup(grove: Stand, sizes: PackedInt32Array, skip: Dictionary) -> void:
	stand = grove
	hidden = skip.duplicate()
	faces = sizes
	for limit: float in LIMITS:
		limits.append(limit*limit/(13.*13.))
	for i in faces.size():
		members.append(PackedInt32Array())
		uploads.append(PackedFloat32Array())


func collect(eye: Vector3) -> void:
	var start := Time.get_ticks_usec()
	var next: Array[PackedInt32Array] = []
	for i in faces.size():
		next.append(PackedInt32Array())
	var at := Vector2(eye.x,eye.z)
	for key: Vector2i in stand.blocks:
		if at.distance_squared_to(stand.centre(key))>420.*420.:
			continue
		for id: int in stand.blocks[key]:
			if hidden.has(id):
				continue
			var p := stand.positions[id]
			p.y = clampf(eye.y,p.y,p.y+stand.sizes[id])
			var level := limits.bsearch(eye.distance_squared_to(p)*stand.inverse_area[id])
			if level<LEVELS:
				next[stand.kinds[id]*LEVELS+level].append(id)
	displayed = 0
	triangles = 0
	dirty.clear()
	for i in next.size():
		var rows := next[i]
		displayed += rows.size()
		triangles += rows.size()*faces[i]
		if rows==members[i]:
			continue
		dirty.append(i)
		members[i] = rows
		if rows.is_empty():
			continue
		var data := PackedFloat32Array()
		for id: int in rows:
			data.append_array(stand.transforms[id])
		var capacity := uploads[i].size()
		if capacity<data.size():
			capacity = maxi(4,ceili(rows.size()*1.25))*STRIDE
		data.resize(capacity)
		uploads[i] = data
	elapsed = Time.get_ticks_usec()-start
