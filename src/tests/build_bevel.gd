extends SceneTree
# A softened block must still be a closed box of the same size, facing outward,
# with no vertex more than the plain one.
# godot --headless --path src -s res://tests/build_bevel.gd
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print("PASS " if ok else "FAIL ",label)


func one(size: Vector3, pose: Transform3D, soft: bool):
	var kit := BuildWorks.new({"main":"#6b4a2c","trim":"#8a8f92"},"bevel",1)
	kit.bevelled = soft
	kit.block("steel",pose,size)
	return kit.chunks.values()[0]


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	await process_frame
	var tilted := Transform3D(Basis.from_euler(Vector3(.3,.9,-.4)),Vector3(2,1,-3))
	for size in [Vector3(1,2,.3),Vector3(.3,.4,2),Vector3(3,.2,.2),Vector3(.5,.5,.5)]:
		for pose in [Transform3D.IDENTITY,tilted]:
			var plain = one(size,pose,false)
			var soft = one(size,pose,true)
			check(soft.pos.size()==plain.pos.size() and soft.order.size()==44*3 and plain.order.size()==36,"%s: same vertices, 44 triangles" % size)
			# Merge corners by place: a closed shape uses each edge once each way.
			var spots := {}
			var edges := {}
			var inward := 0
			var thin := 0
			for i in range(0,soft.order.size(),3):
				var ids := []
				for k in 3:
					var p: Vector3 = soft.pos[soft.order[i+k]].snappedf(.0001)
					if not spots.has(p):
						spots[p] = spots.size()
					ids.append(spots[p])
				var a: Vector3 = soft.pos[soft.order[i]]
				var up: Vector3 = (soft.pos[soft.order[i+2]]-a).cross(soft.pos[soft.order[i+1]]-a)
				inward += int(up.dot(a-pose.origin)<=0)
				thin += int(up.length()<.000001)
				for k in 3:
					var way := [ids[k],ids[(k+1)%3]]
					edges[way] = edges.get(way,0)+1
			var open := 0
			for way in edges:
				open += int(edges[way]!=1 or edges.get([way[1],way[0]],0)!=1)
			check(spots.size()==24 and open==0,"closed all round (%d open)" % open)
			check(inward==0 and thin==0,"every sliver faces out (%d in, %d flat)" % [inward,thin])
			var box := AABB(pose.affine_inverse()*soft.pos[0],Vector3.ZERO)
			for p in soft.pos:
				box = box.expand(pose.affine_inverse()*p)
			check(box.size.is_equal_approx(size),"the same size outside")
	check(BuildBevel.cut(Vector3(1,1,.02))==0 and BuildBevel.cut(Vector3(.1,.1,.1))==0,"thin boards and small fittings stay plain")
	var plots = zone.get_node("Game").plots
	var before := 0
	var after := 0
	var took := 0
	for spec in plots.plan.buildings:
		if spec.size=="wall":
			continue
		for soft in [false,true]:
			var start := Time.get_ticks_usec()
			var kit := BuildWorks.new(plots.plan.factions[spec.faction],spec.id,3)
			kit.bevelled = soft
			BuildSite.MAKERS[spec.id].call(spec.id,kit,3)
			var count := 0
			for chunk in kit.chunks.values():
				count += chunk.order.size()/3
			if soft:
				after += count
				took += Time.get_ticks_usec()-start
			else:
				before += count
				took -= Time.get_ticks_usec()-start
	print("VIS bevel triangles all_buildings=%d -> %d  extra_build_ms_each=%.1f" % [before,after,took/1000./plots.plan.buildings.size()])
	check(after>before and after<before*2.6,"a finished building costs a few thousand triangles more")
	print("BUILD_BEVEL passed=",passed," failed=",failed)
	quit(1 if failed else 0)
