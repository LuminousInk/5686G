extends RefCounted

# Walk from the gate to both bunk houses, all six worker lots, co-op,
# company store, shift bus stop, rail cut and foremen's porches. Approach to
# within 0.75 m of the reserved footprint. Never cross an assumed doorway.
const Plat = preload("res://world/taylor/plat.gd")
const WALK := [
	[115,73],[115,97],[108.75,97],[115,97],[115,111],[108.75,111],[115,111],[115,73],
	[103,73],[103,67.75],[103,78.25],[103,73],
	[90,73],[90,67.75],[90,78.25],[90,73],
	[77,73],[77,67.75],[77,78.25],[77,73],
	[65,73],[65,89],[65,51],[90,51],[90,48],[94,48],[97,45.15],[115,45.15],
	[115,22],[103,25],[86,26],[79,21],[74,10],[78,7],[78,-2],[84,-5],
	[84,-47],[84,-108],[74,-108],[74,-112.25],[74,-108],[54,-108],[54,-112.25]
]


static func verify(site: Node3D, plan, expect: Callable) -> void:
	var streets: MeshInstance3D = site.get_node("TaylorStreets")
	var ground := TriangleMesh.new()
	if not ground.create_from_faces(streets.mesh.get_faces()):
		expect.call(false,"Missing street faces")
		return
	var probes := 0
	for lot in Plat.HOMES:
		var pose: Transform3D = plan.home_pose(lot)
		if not pose.is_finite():
			expect.call(false,"Missing foundation "+lot[0])
			continue
		var front := Vector2(pose.basis.z.x,pose.basis.z.z).normalized()
		var center := Vector2(lot[2],lot[3])
		var street := Vector2(center.x,73)
		if lot[0].begins_with("bunk"):
			street = Vector2(115,center.y)
		elif lot[0].begins_with("foreman"):
			street = Vector2(center.x,-108)
		var heading := center.direction_to(street)
		expect.call(front.dot(heading)>.9999,"House faces away from its frontage "+lot[0])
		var porch := center+heading*5.75
		expect.call(WALK.any(func(mark): return Vector2(mark[0],mark[1]).is_equal_approx(porch)),"No walking check for "+lot[0])
		var house := site.get_node_or_null("taylor_"+lot[0])
		if house:
			expect.call(house.global_transform.is_equal_approx(pose),"House off its lot "+lot[0])
		# Sample the whole width of a 90 cm passage from threshold to street.
		# Compare with the visible surface, independently of the routing table.
		for depth in 9:
			for side in [-.45,0.,.45]:
				var p := porch.lerp(street,(depth+.07)/9.)+heading.orthogonal()*float(side)
				var at: Vector2 = p+plan.datum
				var aim := Vector3(at.x,plan.ground(p),at.y)
				var hit := ground.intersect_segment(streets.to_local(aim+Vector3.UP),streets.to_local(aim-Vector3.UP))
				var lift: float = INF if hit.is_empty() else streets.to_global(hit.position).y-aim.y
				expect.call(lift>.005 and lift<.042,"Front path gap "+lot[0]+" at "+str(p))
				probes += 1
	print("TAYLOR frontages=",Plat.HOMES.size()," path_probes=",probes)
