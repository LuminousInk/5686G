extends RefCounted

# The capture tool, Quick drive, Web and desktop all read these same six
# world-space marks per stop. Never drive a camera with recorded screen pixels.
const TRAVEL := 4.
const PAUSE := .6
var shots: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://ui/location_shots.json"))
var visits: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://ui/pilgrimage.json"))
var sequence := PackedStringArray()
var marks := PackedVector3Array()
var active := false
var index := 0
var elapsed := 0.
var settling := false
var wait := 0.


func play(view,start: String,local := false) -> void:
	if active and not local:
		active = false
		return
	sequence.clear()
	if local and shots.has(start) and view.atlas.has(start):
		# End in the air above the entrance so either flight or driving
		# takes over at the chosen site. These angles share one map stop.
		for key: String in visits:
			if visits[key].stop==start:
				sequence.append(key)
		sequence.append(start)
	else:
		var stops := shots.keys()
		var first := maxi(stops.find(start),0)
		for i in stops.size():
			var key: String = stops[(first+i)%stops.size()]
			if view.atlas.has(key):
				sequence.append(key)
	if sequence.is_empty():
		return
	active = true
	index = 0
	view.take_off()
	cut(view)


func cut(view) -> void:
	var key := sequence[index]
	var shot: Dictionary = shots[key] if shots.has(key) else visits[key]
	marks.clear()
	for v: Array in shot.marks:
		marks.append(Vector3(v[0],v[1],v[2]))
	elapsed = -PAUSE
	settling = true
	wait = 0.
	view.eye.fov = shot.fov
	frame(view.eye,0.)
	view.stream(view.eye.position,true)
	view.area = shot.get("stop",key)
	view.arrival = Vector2(view.eye.position.x,view.eye.position.z)


func arc(i: int,t: float) -> Vector3:
	var p := marks[i].lerp(marks[i+1],t)
	var q := marks[i+1].lerp(marks[i+2],t)
	return p.lerp(q,t)


func frame(eye: Camera3D,t: float) -> void:
	eye.position = arc(0,t)
	eye.look_at(arc(3,t))


func prepare(view,dt: float) -> void:
	if not active or not settling or view.parked:
		return
	# A cut can cross an entire city. Publish the new sector before moving
	# the lens, just as the movie recorder does when changing districts.
	var world = view.world
	for i in 6:
		world.sectors._process(dt)
		world.cities._process(dt)
		if i<2 and not world.uplands.queue.is_empty():
			world.uplands._process(dt)


func advance(view,dt: float) -> bool:
	if not active:
		return false
	if settling:
		# Let the live streamer draw the new district before the dolly begins.
		var sectors = view.world.sectors
		wait += dt
		var id: String = view.area
		if view.stops.posts.has(id):
			id = "capitol"
		if wait<10. and (sectors.jobs.has(id) or sectors.building.has(id)):
			return true
		# Distant blocks continue streaming independently. A slow alley
		# outside the shot should never hold the camera at a finished gate.
		if wait<1.6 and (view.world.cities.busy() or not view.world.uplands.queue.is_empty()):
			return true
		settling = false
	elapsed += dt
	frame(view.eye,clampf(elapsed/TRAVEL,0.,1.))
	view.arrival = Vector2(view.eye.position.x,view.eye.position.z)
	if elapsed>=TRAVEL+PAUSE:
		index += 1
		if index>=sequence.size():
			active = false
		else:
			cut(view)
	return true
