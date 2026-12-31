extends SceneTree
# Real Godot node lifecycle, synthetic litter owner; not a campaign proof.
const Landing := preload("res://weather/storm_tin_landing.gd")
var passed:=0
var failed:=0

class LandHarness extends Node3D:
	var litter:=Node3D.new()
	var keeps:=0
	func _ready() -> void:
		add_child(litter)
	func keep(node: Node3D) -> void:
		node.reparent(litter)
		keeps+=1


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok:passed+=1
	else:failed+=1
	print("STORM_TIN_LANDING ","PASS " if ok else "FAIL ",label)


func sheet(air: Node3D) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=BoxMesh.new()
	air.add_child(node)
	node.global_transform=Transform3D(Basis(Vector3.UP,.43),Vector3(2.2,.25,-3.8))
	return node


func run() -> void:
	var air:=Node3D.new()
	root.add_child(air)
	air.position=Vector3(1,0,2)
	var node:=sheet(air)
	var landed:=node.global_transform
	var row: Dictionary={"node":node,"down":true,"pending_land":true}
	Landing.keep_when_ready(air,row,null,0.)
	check(row.pending_land and node.get_parent()==air and node.global_transform.is_equal_approx(landed),"early impact stays stationary under live Air when land is nil")
	var land:=LandHarness.new()
	root.add_child(land)
	land.position=Vector3(-2,1,4)
	Landing.keep_when_ready(air,row,land,.01)
	check(row.pending_land and node.get_parent()==air and land.keeps==0,"valid land at cleanup dust threshold cannot retire early sheet")
	Landing.keep_when_ready(air,row,land,.011)
	check(not row.pending_land and node.get_parent()==land.litter and node.global_transform.is_equal_approx(landed) and land.keeps==1,"positive dust transfers once, preserving real global transform")
	Landing.keep_when_ready(air,row,land,.5)
	check(land.keeps==1 and land.litter.get_children().count(node)==1,"later frames cannot duplicate transfer")
	var stale:=sheet(air)
	var stale_row: Dictionary={"node":stale,"down":true,"pending_land":true}
	stale.free()
	Landing.keep_when_ready(air,stale_row,land,.5)
	check(not stale_row.pending_land and land.keeps==1,"freed pending row safely retired")
	var queued:=sheet(air)
	var queued_row: Dictionary={"node":queued,"down":true,"pending_land":true}
	queued.queue_free()
	Landing.keep_when_ready(air,queued_row,land,.5)
	check(not queued_row.pending_land and land.keeps==1,"queued-for-deletion pending row never reparented")
	var moved:=sheet(air)
	var moved_row: Dictionary={"node":moved,"down":true,"pending_land":true}
	moved.reparent(land.litter)
	Landing.keep_when_ready(air,moved_row,land,.5)
	check(not moved_row.pending_land and land.keeps==1,"row already moved to another owner is retired without transfer")
	var wait_node:=sheet(air)
	var wait_row: Dictionary={"node":wait_node,"down":true,"pending_land":true}
	var dying:=LandHarness.new()
	root.add_child(dying)
	dying.queue_free()
	Landing.keep_when_ready(air,wait_row,dying,.5)
	check(wait_row.pending_land and wait_node.get_parent()==air,"land queued for retirement cannot receive a sheet")
	var no_litter:=LandHarness.new()
	root.add_child(no_litter)
	no_litter.litter.queue_free()
	Landing.keep_when_ready(air,wait_row,no_litter,.5)
	check(wait_row.pending_land and wait_node.get_parent()==air,"queued litter itself cannot receive a sheet")
	no_litter.queue_free()
	Landing.keep_when_ready(air,wait_row,land,.5)
	check(not wait_row.pending_land and wait_node.get_parent()==land.litter and land.keeps==2,"replacement valid litter accepts pending sheet once")
	var cancelled:=sheet(air)
	var cancelled_row: Dictionary={"node":cancelled,"down":true,"pending_land":true}
	Landing.keep_when_ready(air,cancelled_row,null,0.)
	air.queue_free()
	for i in 2:await process_frame
	check(not is_instance_valid(cancelled) and is_instance_valid(node),"cancelled Air retires its pending sheet, transferred sheet survives")
	land.queue_free()
	await process_frame
	print("STORM_TIN_LANDING_RESULT ",passed,"/",failed," fixture_only=true")
	quit(0 if failed==0 else 2)
