extends SceneTree

# Synthetic cube geometry checks the provider callback contract only.
# No model qualification, user save, private pack, or ordinary traffic claim.
const Traffic = preload("res://world/south/congress_traffic.gd")
var passed := 0
var failed := 0


class SampleBatch:
	extends RefCounted
	var batches := {}
	var mesh := BoxMesh.new()
	var calls := 0
	var refuse_at := 0
	var omit_group := false

	func place(key: String, role: String, foot: Vector3, length: float, yaw: float, _reach: float, normal: Vector3) -> Vector3:
		calls += 1
		if refuse_at==calls:
			return Vector3.ZERO
		if not batches.has(key):
			batches[key] = {"poses":[],"roles":[]}
		var scale := Vector3.ONE*length
		var pose := Transform3D((Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,deg_to_rad(yaw))).scaled(scale),foot)
		batches[key].poses.append(pose)
		batches[key].roles.append(role)
		return scale

	func source(_key: String) -> Dictionary:
		return {"parts":[[mesh,Transform3D.IDENTITY]]}

	func publish(parent: Node3D) -> void:
		for key: String in batches:
			if omit_group and key=="bike":
				continue
			var entry: Dictionary = batches[key]
			var group := Node3D.new()
			group.name = "Source_"+key
			group.set_meta("roles",entry.roles)
			group.set_meta("placements",entry.poses)
			parent.add_child(group)
			if entry.poses.size()==1:
				var view := MeshInstance3D.new()
				view.mesh = mesh
				view.transform = entry.poses[0]
				group.add_child(view)
			else:
				var multi := MultiMesh.new()
				multi.transform_format = MultiMesh.TRANSFORM_3D
				multi.mesh = mesh
				multi.instance_count = entry.poses.size()
				for i in entry.poses.size():
					multi.set_instance_transform(i,entry.poses[i])
				var view := MultiMeshInstance3D.new()
				view.multimesh = multi
				group.add_child(view)


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS ",label)
	else:
		failed += 1
		print("FAIL ",label)


func flat(_x: float,_z: float) -> float:
	return 0.


func district() -> Node3D:
	var node := Node3D.new()
	root.add_child(node)
	return node


func check_body(parent: Node3D) -> bool:
	var body := parent.get_node_or_null("CongressTraffic") as StaticBody3D
	if not body or body.get_child_count()!=13 or not Traffic.reviewed_groups(body):
		return false
	var expected := {}
	var counts := {}
	for row: Array in Traffic.STOPS:
		if not Traffic.REVIEWED_COUNTS.has(row[0]):
			continue
		expected[row[1]] = Vector3(row[2],-.079 if row[0]=="bike" else -.025,row[3])
		counts[row[0]] = counts.get(row[0],0)+1
	var seen := {}
	for node in body.get_children():
		if not node is CollisionShape3D:
			continue
		if not expected.has(str(node.name)) or seen.has(str(node.name)):
			return false
		if not node.shape is ConcavePolygonShape3D or node.disabled or node.shape.get_faces().is_empty():
			return false
		if not node.position.is_equal_approx(expected[str(node.name)]):
			return false
		seen[str(node.name)] = true
	return seen.size()==10 and counts==Traffic.REVIEWED_COUNTS


func run() -> void:
	var version := Engine.get_version_info()
	check(version.major==4 and version.minor==6 and version.patch==3,"official target Godot 4.6.3")
	if not OS.get_environment("LONESTAR_MODELS").is_empty():
		check(false,"public source-only environment required")
		quit(2)
		return
	var sample := SampleBatch.new()
	var yes := func() -> bool:return true
	var no := func() -> bool:return false
	var make := func():return sample
	var d := district()
	check(not Traffic.install_reviewed(d,flat,Callable(),make,sample.source) and d.get_child_count()==0 and sample.calls==0,"missing qualification callback refused")
	check(not Traffic.install_reviewed(d,flat,no,make,sample.source) and d.get_child_count()==0 and sample.calls==0,"unqualified provider does not fall back")
	check(not Traffic.install_reviewed(d,flat,yes,make,Callable()) and d.get_child_count()==0 and sample.calls==0,"missing source callback refused")
	check(Traffic.install_reviewed(d,flat,yes,make,sample.source) and check_body(d) and sample.calls==10,"exact ten collision and group placements from synthetic source")
	check(not Traffic.install_reviewed(d,flat,yes,make,sample.source) and d.get_child_count()==1 and sample.calls==10,"second install cannot duplicate district traffic")
	d.free()
	var refused := SampleBatch.new()
	refused.refuse_at = 4
	var d2 := district()
	check(not Traffic.install_reviewed(d2,flat,yes,func():return refused,refused.source) and d2.get_child_count()==0 and refused.calls==4,"partial placement refusal leaves district untouched")
	d2.free()
	var bad := SampleBatch.new()
	var d3 := district()
	check(not Traffic.install_reviewed(d3,flat,yes,func():return bad,func(_key:String):return {}) and d3.get_child_count()==0,"missing source faces fail closed")
	d3.free()
	var incomplete := SampleBatch.new()
	incomplete.omit_group = true
	var d4 := district()
	check(not Traffic.install_reviewed(d4,flat,yes,func():return incomplete,incomplete.source) and d4.get_child_count()==0,"incomplete published groups fail atomically")
	d4.free()
	var legacy := district()
	Traffic.install(legacy,flat)
	check(legacy.get_child_count()==0,"public default retains missing-pack legacy behavior")
	legacy.free()
	print("CONGRESS_TRAFFIC_ADAPTER_RESULT passed=%d failed=%d" % [passed,failed])
	quit(0 if failed==0 else 1)
