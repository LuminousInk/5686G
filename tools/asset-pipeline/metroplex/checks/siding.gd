extends RefCounted

# The flange hangs below the running surface. Test the actual outer
# tread vertices against the new rail heads, on both sides of every axle.
static func verify(site) -> bool:
	if not site.meshes.has("railbed"):
		return false
	var steel: PackedVector3Array = site.meshes.railbed.get_faces()
	var checks := 0
	var worst := 0.
	for role in ["freight","flatcar","freight_blue"]:
		var wheels := {}
		var source: Mesh = site.meshes[role]
		for surface in source.get_surface_count():
			var points: PackedVector3Array = source.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for v in points:
				if v.y>.055 or absf(v.z)<.74 or absf(v.z)>.78:
					continue
				var key := Vector2i(roundi(v.x),signi(roundi(v.z)))
				if not wheels.has(key) or wheels[key].y>v.y:
					wheels[key] = v
		if wheels.size()!=8:
			print("Wrong tread count ",role," ",wheels.keys())
			return false
		for car: Transform3D in site.batches[role]:
			for tread: Vector3 in wheels.values():
				var contact := car*tread
				var gap := INF
				for track: Transform3D in site.batches.railbed:
					var local := track.affine_inverse()*contact
					if absf(local.z)>7.14:
						continue
					gap = minf(gap,distance(steel,local))
				if gap>.009:
					print("Off the rail ",role," ",contact," gap=",gap)
					return false
				worst = maxf(worst,gap)
				checks += 1
	print("TREADS ",checks," max_abs_mm=",worst*1000.)
	return checks==32


static func distance(faces: PackedVector3Array, pos: Vector3) -> float:
	var start := pos+Vector3.UP*.15
	var top := -INF
	for i in range(0,faces.size(),3):
		var hit = Geometry3D.ray_intersects_triangle(start,Vector3.DOWN,faces[i],faces[i+1],faces[i+2])
		if hit!=null:
			top = maxf(top,hit.y)
	return absf(top-pos.y)
