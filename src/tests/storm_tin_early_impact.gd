extends SceneTree
# Actual disposable current yard, actual StormAir.tear ray hit and real
# StormLand. Controlled time and test floor are fixture-only inputs.
var passed:=0
var failed:=0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok:passed+=1
	else:failed+=1
	print("STORM_EARLY_IMPACT ","PASS " if ok else "FAIL ",label)


func run() -> void:
	var scene:=load("res://main.tscn") as PackedScene
	if not scene:quit(2);return
	var zone:=scene.instantiate()
	root.add_child(zone)
	for i in 15:await physics_frame
	var game=zone.get_node_or_null("Game")
	if not is_instance_valid(game) or not is_instance_valid(game.storm):quit(2);return
	var storm: Weather=game.storm
	var initial: bool=storm.phase==Weather.Phase.CALM and not is_instance_valid(storm.land) and storm.free_moment()
	check(initial,"fresh actual yard has no prior land")
	if not initial or not storm.begin_service():quit(2);return
	var air:=storm.parts[1] as StormAir
	air.set_process(false)
	storm.set_process(false)
	storm.set_physics_process(false)
	storm.seek(-5.)
	# Actual live-space controlled floor, outside the player's scene routes.
	var floor:=StaticBody3D.new()
	floor.collision_layer=1
	floor.collision_mask=0
	var shape:=CollisionShape3D.new()
	var slab:=BoxShape3D.new()
	slab.size=Vector3(4,.2,4)
	shape.shape=slab
	floor.add_child(shape)
	zone.add_child(floor)
	floor.global_position=Vector3(0,50,0)
	for i in 2:await physics_frame
	var node:=MeshInstance3D.new()
	node.mesh=StormKit.sheet()
	air.add_child(node)
	node.global_position=Vector3(0,50.3,0)
	var row: Dictionary={"node":node,"down":false,"loose":true,"speed":Vector3(0,-2,0),"turn":Vector3.RIGHT}
	air.tins=[row]
	air.tear(.1)
	var hit: bool=storm.phase==Weather.Phase.NEAR and not is_instance_valid(storm.land) and row.down and row.get("pending_land",false) and node.get_parent()==air and absf(node.global_position.y-50.15)<.02
	check(hit,"actual game ray hits early floor with no StormLand; landed sheet remains live")
	if not hit:quit(2);return
	var landed:=node.global_transform
	air.tear(.1)
	check(row.pending_land and node.get_parent()==air and node.global_transform.is_equal_approx(landed),"subsequent near tick neither moves nor transfers sheet")
	storm.seek(0.)
	air.tear(.1)
	check(is_instance_valid(storm.land) and storm.dust<=.01 and row.pending_land and node.get_parent()==air,"actual inside creates land but zero-dust cleanup cannot steal pending sheet")
	storm.dust=.2
	storm.land.show_dust(storm.dust,true)
	air.tear(.1)
	check(not row.pending_land and node.get_parent()==storm.land.litter and node.global_transform.is_equal_approx(landed),"actual positive dust transfers landed sheet to real StormLand")
	air.tear(.1)
	check(storm.land.litter.get_children().count(node)==1 and node.global_transform.is_equal_approx(landed),"later actual tear tick cannot duplicate transfer or move landed sheet")
	var queued:=MeshInstance3D.new()
	air.add_child(queued)
	var queued_row: Dictionary={"node":queued,"down":true,"pending_land":true}
	queued.queue_free()
	air.tins=[queued_row]
	air.tear(.1)
	check(not queued_row.pending_land,"actual wind loop retires queued pending node before transfer")
	var cancelled:=MeshInstance3D.new()
	air.add_child(cancelled)
	var cancelled_row: Dictionary={"node":cancelled,"down":true,"pending_land":true}
	storm.dust=0.
	air.tins=[cancelled_row]
	air.tear(.1)
	check(cancelled_row.pending_land and cancelled.get_parent()==air,"on zero dust a pending sheet still belongs to Air")
	storm.settle(false)
	for i in 2:await process_frame
	check(not is_instance_valid(cancelled) and is_instance_valid(node) and storm.phase==Weather.Phase.CALM,"actual storm cancellation retires untransferred Air node only")
	zone.queue_free()
	for i in 2:await process_frame
	print("STORM_EARLY_IMPACT_RESULT ",passed,"/",failed," fixture_only=true")
	quit(0 if failed==0 else 2)
