extends RefCounted

# Compare the visible pavement to independent terrain physics in both aisles.
# Offset probes off cell edges to avoid ambiguous triangle seam hits.
static func check(site: Node3D, id: String) -> bool:
	var physics := site.get_world_3d().direct_space_state
	var origin := site.get_parent_node_3d().global_position
	origin.y = -15. if id=="wattz" else -33.
	var area := Rect2i(80,22,20,8) if id=="wattz" else Rect2i(13,12,11,10)
	var layer: MeshInstance3D = site.get_node("Apron")
	var faces := layer.mesh.get_faces()
	var lowest := INF
	var highest := -INF
	for x in range(area.position.x,area.end.x):
		for z in range(area.position.y,area.end.y):
			var start := origin+Vector3(x+.037,2.,z+.013)
			var ray := PhysicsRayQueryParameters3D.create(start,start+Vector3.DOWN*6.)
			var hit := physics.intersect_ray(ray)
			if hit.is_empty() or not hit.collider is Terrain3D:
				push_error("Expected open ground at "+str(start))
				return false
			var local := layer.to_local(start)
			var top := -INF
			for i in range(0,faces.size(),3):
				var v = Geometry3D.ray_intersects_triangle(local,Vector3.DOWN,faces[i],faces[i+1],faces[i+2])
				if v!=null:
					top = maxf(top,layer.to_global(v).y)
			var gap: float = top-hit.position.y
			lowest = minf(lowest,gap)
			highest = maxf(highest,gap)
			if gap<.005 or gap>.042:
				push_error("Pavement offset %s at %s" % [gap,start])
				return false
	print("PAVEMENT ",id," n=",area.get_area()," clearance=",lowest,"..",highest)
	return true
