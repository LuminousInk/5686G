extends Node3D

# Source-only opt-in. First Watch owns its own opening, input, dawn and story.
# Never show or activate the recovered line service before a real signed dawn.
# Current normal E/touch/joy-A goes through Interact; First Watch keeps its L log.
const Bridge := preload("res://afterstorm/current_service_bridge.gd")
const GridEffects := preload("res://afterstorm/audio/grid_effects_current.gd")
const PublicRaw := preload("res://afterstorm/public_source_closure.gd")
const PINS := "res://afterstorm/current_service_asset_pins.json"
const ANCHORS := [Vector3(-8.27,.003,.13),Vector3(8.27,.003,.13)]
const TURNS := [.49,-.49]
const CASES := [[Vector3(.57,1.89,.49),Vector3(0,.945,.013)],[Vector3(.144,2.,.144),Vector3(0,2.89,-.136)]]
const NAV_LAYER := 2
const MAX_PROBES := 64
var game
var bridge
var wait := 0.
var assets_checked := false
var assets_ok := false
var route_verified := false
var last_approaches: Array[Vector3]=[]

func _init(session) -> void:
	game=session
	name="AfterstormServiceAccess"

func signed_dawn() -> bool:
	return game.watch!=null and game.convoy.active() and game.convoy.day>=2 and game.story.has("first_watch")

func open_moment() -> bool:
	return signed_dawn() and game.hp>0 and not game.watch.busy() and not game.watch.legacy() and not game.car.driving and Thumbs.in_yard(game) and not game.yard.defense.active and not game.corridor.active

func _physics_process(delta: float) -> void:
	if not signed_dawn():
		if is_instance_valid(bridge):
			bridge.queue_free()
			bridge=null
		route_verified=false
		return
	if is_instance_valid(bridge):return
	wait=maxf(0.,wait-delta)
	if wait>0. or not open_moment():return
	wait=3.
	if not assets_checked:
		assets_checked=true
		assets_ok=exact_assets()
		if not assets_ok:push_warning("Afterstorm optional service: exact original source resources not available.")
	if not assets_ok:return
	if not route_clear():return
	var node := Bridge.new()
	add_child(node)
	if not node.setup(game,true,true):
		node.queue_free()
		push_warning("Afterstorm optional service: current original audio or scene dependencies not ready.")
		return
	bridge=node
	route_verified=true
	bridge.allow_after_intro(true)
	print("AFTERSTORM_CURRENT_SERVICE_READY original two posts, current authentic yard, actual cleared approaches")

func owns(body: Object) -> bool:
	return is_instance_valid(bridge) and body is Node and body.has_meta("afterstorm_circuit") and bridge.grid.boxes.has(body)

func hint(body: Object) -> String:
	if not owns(body) or not open_moment():return ""
	# Retain actual First Watch's L record control; mobile E/touch/A still works.
	return bridge.focus_breaker(body).replace("   [L]","")

func use(body: Object) -> bool:
	return owns(body) and open_moment() and bridge.use_breaker(body)

func exact_assets(raw_source=null) -> bool:
	if raw_source!=null and not raw_source is PublicRaw:return false
	var raw: Variant=JSON.parse_string(FileAccess.get_file_as_string(PINS))
	if not raw is Dictionary:return false
	var data: Dictionary=raw
	if data.get("source_commit","")!="73a0bcfeb1a81918ac922349561c7493d3c4f55e":return false
	var resources: Dictionary=data.get("resources",{})
	if resources.size()!=15:return false
	for path in resources:
		if not String(path).begins_with("res://afterstorm/"):return false
		var row: Dictionary=resources[path]
		var bytes: PackedByteArray = raw_source.read(path,row) if raw_source!=null else FileAccess.get_file_as_bytes(path)
		if bytes.size()!=int(row.get("bytes",-1)) or GridEffects.git_blob(bytes)!=row.get("git_blob",""):return false
	return Bridge.source_available()

func pose(i: int) -> Transform3D:
	return game.global_transform*Transform3D(Basis(Vector3.UP,TURNS[i]),ANCHORS[i])

func free_box(shape_size: Vector3, frame: Transform3D) -> bool:
	var shape := BoxShape3D.new()
	# Ignore only the bottom 3 cm of intentional contact with the depot floor.
	shape.size=shape_size-Vector3(.01,.06,.01)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape=shape
	query.transform=frame
	query.collision_mask=1
	query.exclude=[game.player.get_rid()]
	query.margin=.003
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func floor_at(at: Vector3) -> Dictionary:
	return game.ray(at+Vector3.UP*2.,at-Vector3.UP*3.,[game.player.get_rid()])

func free_capsule(at: Vector3) -> bool:
	var capsule := CapsuleShape3D.new()
	capsule.radius=.32
	capsule.height=1.80
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape=capsule
	query.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*.935)
	query.collision_mask=1
	query.exclude=[game.player.get_rid()]
	query.margin=.006
	if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():return false
	# Future service post footprints must not become a step or choke in this route.
	for i in ANCHORS.size():
		var local := pose(i).affine_inverse()*at
		if absf(local.x)<.285+.32 and absf(local.z-.013)<.245+.32:return false
	return true

func route_clear() -> bool:
	var map: RID=get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map)==0:return false
	last_approaches.clear()
	for i in ANCHORS.size():
		var frame := pose(i)
		var floor_hit := floor_at(frame.origin)
		if floor_hit.is_empty() or floor_hit.normal.y<.75 or absf(floor_hit.position.y-frame.origin.y)>.13:return false
		for row in CASES:
			if not free_box(row[0],frame*Transform3D(Basis.IDENTITY,row[1])):return false
		if not approach(i,map):return false
	return last_approaches.size()==2

func approach(i: int,map: RID) -> bool:
	var frame := pose(i)
	var target := frame*Vector3(0,1.30,.25)
	# Use an actual front/side ray-accessible standing point, not a screen-space hit.
	for n in 8:
		var angle := TAU*float(n)/8.
		var near := frame*Vector3(sin(angle)*1.8,0,cos(angle)*1.8)
		var floor_hit := floor_at(near)
		if floor_hit.is_empty() or floor_hit.normal.y<.8:continue
		var at: Vector3=floor_hit.position
		if not free_capsule(at):continue
		if not game.ray(at+Vector3.UP*1.6,target,[game.player.get_rid()]).is_empty():continue
		var start: Vector3=game.player.global_position
		var path := NavigationServer3D.map_get_path(map,start,at,true,NAV_LAYER)
		if path.size()<2 or path[path.size()-1].distance_to(at)>.75 or path[0].distance_to(start)>1.0:continue
		var probes := 0
		var okay := true
		for p in range(1,path.size()):
			var gap := path[p-1].distance_to(path[p])
			var count := maxi(1,ceili(gap/.7))
			for j in count+1:
				probes+=1
				if probes>MAX_PROBES:
					okay=false;break
				var point := path[p-1].lerp(path[p],float(j)/count)
				var ground := floor_at(point)
				if ground.is_empty() or ground.normal.y<.75 or not free_capsule(ground.position):
					okay=false;break
			if not okay:break
		if okay:
			last_approaches.append(at)
			return true
	return false
