extends Node3D
# What two hundred years have left beside the open road: dead cars, a trailer, a line of poles, crash rail where the
# ground falls away, signs, tyre treads, litter. It is thrown stretch by stretch, always the same way for the same stretch.
# Nothing lies on the lanes, in a place, in the lot of a stop, or where something else already stands.

const Originals = preload("res://world/look/originals.gd")
const KIT := "res://world/look/maps/verge.glb"
const SPAN := 96.	# metres of road thrown at a time
const CARS := ["sedan_a","sedan_b","sedan_c","wagon","pickup"]
# What a body runs into: size, middle.
const SOLID := {"sedan_a":[Vector3(1.8,1.3,5.),Vector3(0,.72,0)],"sedan_b":[Vector3(1.8,1.2,5.2),Vector3(0,.62,0)],"sedan_c":[Vector3(1.8,1.2,5.),Vector3(0,.62,0)],
	"wagon":[Vector3(1.85,1.5,5.4),Vector3(0,.78,0)],"pickup":[Vector3(1.9,1.6,5.3),Vector3(0,.85,0)],"trailer":[Vector3(2.5,3.9,11.6),Vector3(0,1.97,0)],
	"pole_a":[Vector3(.34,9.,.34),Vector3(0,4.5,0)],"pole_b":[Vector3(.34,9.,.34),Vector3(0,4.5,0)],"pole_c":[Vector3(.34,9.,.34),Vector3(0,4.5,0)],"pole_d":[Vector3(.34,2.8,.34),Vector3(0,1.4,0)],
	"rail_a":[Vector3(.24,.84,4.1),Vector3(0,.42,0)],"rail_b":[Vector3(.5,.84,4.1),Vector3(-.1,.42,0)]}
const FAR := {"pole":[230.,330.],"trailer":[200.,300.],"rail":[120.,190.],"sign":[90.,140.],"litter":[34.,60.],"shred":[45.,80.],"camp":[60.,110.]}
var world
var on_land: Callable	# whether a spot, in the atlas, is in a town
var phone := Picture.simple()
var coat: ShaderMaterial
var meshes := {}
var laid := {}	# [road, stretch]: what was thrown there
var at_work := []	# pieces still to be stood, nearest stretch first
var stood := 0
var north_seen := false


func setup(corridor, mat: ShaderMaterial, kit: Dictionary, town: Callable) -> void:
	name = "Verges"
	world = corridor
	on_land = town
	meshes = kit
	coat = mat
	coat.set_shader_parameter("loose",true)
	coat.set_shader_parameter("upkeep",.25)
	coat.set_shader_parameter("ruddy",.8)
	coat.set_shader_parameter("rust",1.)


func reach() -> float:
	return 240. if phone else 340.


# A little each tick: one stretch is thrown, or two pieces of it are stood.
# Full original pack may become available after the look first streamed a
# distant stretch. Remove only this look's affected stretches, then let
# the same deterministic seed rebuild all non-reserved placements.
func retract_north() -> void:
	if north_seen or Originals.North.country==null:
		return
	north_seen = true
	for key: Vector2i in laid.keys():
		var root: Node3D = laid[key]
		if not is_instance_valid(root):
			continue
		var touches := false
		for view: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
			var atlas: Transform3D = Transform3D(Basis.IDENTITY,-world.position)*view.global_transform
			if Originals.north_bounds(atlas*view.mesh.get_aabb()):
				touches = true
				break
		if not touches:
			for shape: CollisionShape3D in root.find_children("*","CollisionShape3D",true,false):
				if not shape.shape is BoxShape3D:
					continue
				var atlas: Transform3D = Transform3D(Basis.IDENTITY,-world.position)*shape.global_transform
				var size: Vector3 = shape.shape.size
				if Originals.north_bounds(atlas*AABB(-size*.5,size)):
					touches = true
					break
		if touches:
			stood -= root.find_children("*","MeshInstance3D",true,false).size()
			root.queue_free()
			laid.erase(key)
	at_work = at_work.filter(func(job): return is_instance_valid(job[0]) and not job[0].is_queued_for_deletion())


func tend(at: Vector3) -> void:
	retract_north()
	var here: Vector3 = at-world.position
	here.y = 0
	if at_work.is_empty():
		for key: Vector2i in laid.keys():
			if not is_instance_valid(laid[key]) or (laid[key].get_meta("middle") as Vector3).distance_to(here)>reach()+SPAN*1.5:
				if is_instance_valid(laid[key]):
					laid[key].queue_free()
				laid.erase(key)
		var next := Vector2i.MAX
		var least := INF
		for number in world.roads.size():
			var road = world.roads[number]
			if "tracks" in road or not road.visible:
				continue
			var along: float = road.curve.get_closest_offset(here)
			if road.curve.sample_baked(along).distance_to(here)>reach():
				continue
			for i in range(floori((along-reach())/SPAN),floori((along+reach())/SPAN)+1):
				if i<0 or (i+1)*SPAN>road.curve.get_baked_length() or laid.has(Vector2i(number,i)):
					continue
				var far: float = road.curve.sample_baked((i+.5)*SPAN).distance_to(here)
				if far<least and far<reach()+SPAN*.5:
					least = far
					next = Vector2i(number,i)
		if next!=Vector2i.MAX:
			throw(next)
		return
	for i in 2:
		if not at_work.is_empty():
			var job: Array = at_work.pop_front()
			if is_instance_valid(job[0]):
				stand(job[0],job[1],job[2])


# ---- what lies along one stretch

func throw(key: Vector2i) -> void:
	var road = world.roads[key.x]
	var root := Node3D.new()
	root.name = "Stretch_%d_%d"%[key.x,key.y]
	root.set_meta("middle",road.curve.sample_baked((key.y+.5)*SPAN))
	add_child(root)
	root.global_position = world.position
	laid[key] = root
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("verge %d %d" % [key.x,key.y])	# neighbours with seeds in a row would all throw alike
	var main: bool = road.half>6.
	var town: bool = on_land.call(root.get_meta("middle"))
	# The line: one side all the way along, a pole missing here and there.
	if not town:
		var side := -1. if key.x%2 else 1.
		for i in 2:
			var state := dice.randf()
			var lean := Basis(Vector3.BACK,dice.randfn()*.035)*Basis(Vector3.RIGHT,dice.randfn()*.03)
			if state<.88:
				add(root,"pole_"+("a" if state<.46 else "b" if state<.58 else "c" if state<.74 else "d"),road,key.y*SPAN+i*48.+6.,side*(road.half+9.5),0.,lean)
	# Cars, where they gave out. On the big road now and then a few together.
	var s := 1. if dice.randf()<.5 else -1.
	var spot := (key.y+dice.randf_range(.1,.9))*SPAN
	var luck := dice.randf()
	if luck<(.62 if main else .34):
		var kind := dice.randi()%5
		for i in (dice.randi_range(2,3) if main and luck<.16 else 1):
			add(root,CARS[(kind+i*2)%5],road,spot+i*6.6,s*(road.half+dice.randf_range(2.4,4.6)),(0. if s>0 else PI)+dice.randfn()*(.55 if i else .25),null,true)
	elif main and luck<.72:
		add(root,"trailer",road,spot,s*(road.half+dice.randf_range(3.4,5.)),(0. if s>0 else PI)+dice.randfn()*.10,null,true)
	# Crash rail on the side where the ground falls away.
	for at: float in [-1.,1.]:
		var start := key.y*SPAN+dice.randf_range(4.,20.)
		var many := dice.randi_range(7,15)
		var luck_ := dice.randf()
		var mid := edge(road,start+many*2.,at*(road.half+1.))
		var out := edge(road,start+many*2.,at*(road.half+9.))
		if town or road.drape(mid).y-floor_at(out)<1.3 or luck_>.8:
			continue
		for i in many:
			if dice.randf()<.9:
				add(root,"rail_b" if dice.randf()<.16 else "rail_a",road,start+i*4.,at*(road.half+1.5),0. if at>0 else PI,null,true)
	if dice.randf()<.34:
		var way := 1. if dice.randf()<.5 else -1.	# the side it stands on, and so the traffic it speaks to
		add(root,"sign_"+["a","b","c"][dice.randi()%3],road,(key.y+dice.randf())*SPAN,way*(road.half+2.2),PI*.5*(-1. if way>0 else 1.)+dice.randfn()*.12,Basis(Vector3.BACK,dice.randfn()*.09))
	for i in dice.randi_range(1,3):
		add(root,"shred",road,(key.y+dice.randf())*SPAN,(1. if dice.randf()<.5 else -1.)*(road.half-dice.randf_range(.3,1.1)),dice.randf()*TAU)
	for i in dice.randi_range(1,3):
		add(root,"litter_a" if dice.randf()<.5 else "litter_b",road,(key.y+dice.randf())*SPAN,(1. if dice.randf()<.5 else -1.)*(road.half+dice.randf_range(2.,6.)),dice.randf()*TAU,null,true)
	if not town and dice.randf()<.10:
		add(root,"camp",road,(key.y+dice.randf())*SPAN,-s*(road.half+dice.randf_range(7.,11.)),dice.randf()*TAU,null,true)


# along: metres down the road. out: metres to its right. turn: 0 faces the way the road runs. lies: it takes the slope of the ground.
func add(root: Node3D, id: String, road, along: float, out: float, turn: float, lean: Variant = null, lies := false) -> void:
	var at := edge(road,along,out)
	if Originals.north_road(-at.z):
		return
	var ahead: Vector3 = road.curve.sample_baked(along+1.)-road.curve.sample_baked(along-1.)
	var facing := Basis(Vector3.UP,atan2(ahead.x,ahead.z)+turn)
	at_work.append([root,id,{"at":at,"facing":facing,"lean":lean,"lies":lies,"road":road,"on":absf(out)<road.half}])


func edge(road, along: float, out: float) -> Vector3:
	along = clampf(along,1.,road.curve.get_baked_length()-1.)
	var mid: Vector3 = road.curve.sample_baked(along)
	var way: Vector3 = (road.curve.sample_baked(along+1.)-road.curve.sample_baked(along-1.)).normalized()
	return Vector3(mid.x,0,mid.z)+way.cross(Vector3.UP).normalized()*out


# The lower of the two ways the ground's mesh may be split.
func floor_at(p: Vector3) -> float:
	return world.relief.verge_floor(p.x,p.z)


# Exact future original Temple station pad + pedestrian ramp/approach, in the
# depot-local world coordinates used by the actual Town.covers() call. Keep
# all other countryside dressing; compare final rotated mesh and solid box,
# not an approximate prop centre. Margin .42 = .32 player capsule + .10.
const TEMPLE_ROCKET_PROTECTED := [
	Rect2(197.3168,-24.32,15.3664,34.64),
	Rect2(204.1,10.32,1.8,4.),
	Rect2(205.,35.,10.,0.),
	Rect2(215.,14.32,0.,20.68),
	Rect2(205.,14.32,10.,0.)]

func temple_rocket_reserved(id: String, place: Transform3D) -> bool:
	var actual: Transform3D = Transform3D(Basis.IDENTITY,world.position)*place
	var bounds: AABB = actual*meshes[id].get_aabb()
	if SOLID.has(id):
		var size: Vector3 = SOLID[id][0]
		var middle: Vector3 = SOLID[id][1]
		bounds = bounds.merge(actual*AABB(middle-size*.5,size))
	var footprint := Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z))
	for reserved_zone: Rect2 in TEMPLE_ROCKET_PROTECTED:
		if reserved_zone.grow(.42).intersects(footprint,true):
			return true
	return false


# The original complete North pack uses its actual atlas interval. The
# partial companion pack alone does not turn this public road interval off.
func north_original_reserved(id: String, place: Transform3D) -> bool:
	if Originals.North.country==null:
		return false
	var bounds: AABB = place*meshes[id].get_aabb()
	if SOLID.has(id):
		var size: Vector3 = SOLID[id][0]
		var middle: Vector3 = SOLID[id][1]
		bounds = bounds.merge(place*AABB(middle-size*.5,size))
	return Originals.north_bounds(bounds)


func stand(root: Node3D, id: String, how: Dictionary) -> void:
	var at: Vector3 = how.at
	var wide := 2.5 if id.begins_with("sedan") or id in ["wagon","pickup"] else 6. if id=="trailer" else .6
	if not bare(at,wide,how.road,how.on):
		return
	var turned: Basis = how.facing
	if how.on:
		at.y = how.road.drape(at).y+.03
	else:
		at.y = floor_at(at)
		# On a bank, a bridge or its ramp nothing would have stayed.
		if absf(how.road.drape(at).y-at.y)>(1.6 if id.begins_with("rail") else 3.2):
			return
	if how.lies:
		var long: float = SOLID[id][0].z*.4 if SOLID.has(id) else 1.
		var wing: float = SOLID[id][0].x*.5 if SOLID.has(id) else 1.
		if id.begins_with("rail"):
			wing = .5
		var f: Vector3 = turned.z*long
		var r: Vector3 = turned.x*wing
		var up := [floor_at(at+f),floor_at(at-f),floor_at(at+r),floor_at(at-r)]
		if absf(up[0]-up[1])>long*.7 or absf(up[2]-up[3])>wing*.7:
			return
		var z: Vector3 = (f*2.+Vector3.UP*(up[0]-up[1])).normalized()
		var y: Vector3 = z.cross((r*2.+Vector3.UP*(up[2]-up[3])).normalized()).normalized()
		if id.begins_with("rail"):
			y = z.cross(r.normalized()).normalized()
		turned = Basis(y.cross(z),y,z)
		at.y = (up[0]+up[1]+up[2]+up[3])*.25
	if how.lean!=null:
		turned = turned*how.lean
	var place := Transform3D(turned,at)
	if temple_rocket_reserved(id,place) or north_original_reserved(id,place):
		return
	if SOLID.has(id):
		var box := BoxShape3D.new()
		box.size = SOLID[id][0]
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = BoxShape3D.new()
		query.shape.size = box.size-Vector3(0,box.size.y*.35,0)	# clear of the ground it stands on
		query.transform = Transform3D(Basis.IDENTITY,world.position)*place*Transform3D(Basis.IDENTITY,SOLID[id][1]+Vector3(0,box.size.y*.175,0))
		if not id.begins_with("rail") and not world.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
			return
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.position = SOLID[id][1]
		body.transform = place
		body.add_child(shape)
		root.add_child(body)
	var node := MeshInstance3D.new()
	node.name = id
	node.mesh = meshes[id]
	node.material_override = coat
	node.transform = place
	node.lod_bias = 4. if id.get_slice("_",0) in ["shred","sign","rail","pole"] else .9 if phone else 2.	# the slight ones fall to pieces when they are thinned
	var far: Array = FAR.get(id.get_slice("_",0),[170.,260.])
	node.visibility_range_end = far[0 if phone else 1]
	if phone and not id in CARS and id!="trailer" or id in ["shred","litter_a","litter_b"]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node,true)
	stood += 1


# Clear of every lane, of the places, the stops and the towns' own ground.
func bare(at: Vector3, wide: float, mine, on: bool) -> bool:
	if world.scenery.reserved(at,wide+2.) or world.game.town and world.game.town.covers(at+world.position,wide+2.):
		return false
	if Vector2(at.x+world.position.x,at.z+world.position.z).length()<190.:
		return false
	for lane in world.roads:
		if on and lane==mine or not lane.nearby(at,wide):
			continue
		var near: float = lane.half+minf(wide,1.)
		for x in range(floori((at.x-near)/lane.BIN),floori((at.x+near)/lane.BIN)+1):
			for z in range(floori((at.z-near)/lane.BIN),floori((at.z+near)/lane.BIN)+1):
				for sample: Vector2 in lane.bins.get(Vector2i(x,z),[]):
					if sample.distance_squared_to(Vector2(at.x,at.z))<near*near:
						return false
	return true
