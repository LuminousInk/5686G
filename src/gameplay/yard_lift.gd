class_name YardLift
extends RefCounted

# Takes up whatever the baked yard has lying on a building plot: rails, sleepers, loose rock. Everything else stays as baked.
# Triangles are cut at the edge of the plot, so a siding ends in a clean line instead of a gap with splinters.
const ROOM := .35
const KEPT := [Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]


# Each plot as the four planes of its outline: [normal, distance] in X and Z.
static func beds(plan: Dictionary) -> Array:
	var rows := []
	for plot in plan.plots:
		if plot.size=="wall":
			continue
		var size := PlotBuild.size_of(plot)
		var turn := deg_to_rad(plot.yaw)
		var at := Vector2(plot.position[0],plot.position[1])
		var across := Vector2(cos(turn),-sin(turn))
		var ahead := Vector2(sin(turn),cos(turn))
		var planes := []
		for edge in [[across,size.x],[-across,size.x],[ahead,size.z],[-ahead,size.z]]:
			planes.append([edge[0],at.dot(edge[0])+edge[1]*.5+ROOM])
		rows.append({"planes":planes,"at":at,"reach":Vector2(size.x,size.z).length()*.5+ROOM})
	return rows


static func apply(zone: Node, plan: Dictionary) -> void:
	var rows := beds(plan)
	for id in ["Sidings","Rocks"]:
		var body := zone.get_node(id)
		var view: MeshInstance3D = body.get_node("Mesh")
		var swept := clear(view.mesh,rows)
		view.mesh = swept
		var block := body.get_node_or_null("Collider") as CollisionShape3D
		if block and block.shape is ConcavePolygonShape3D:
			var faces: PackedVector3Array = block.shape.get_faces()
			var kept := PackedVector3Array()
			for n in range(0,faces.size(),3):
				var near := touching(rows,faces[n],faces[n+1],faces[n+2])
				if near.is_empty():
					kept.append_array([faces[n],faces[n+1],faces[n+2]])
				else:
					for part in trim([[faces[n]],[faces[n+1]],[faces[n+2]]],near):
						for k in range(1,part.size()-1):
							kept.append_array([part[0][0],part[k][0],part[k+1][0]])
			var solid := ConcavePolygonShape3D.new()
			solid.backface_collision = block.shape.backface_collision
			solid.set_faces(kept)
			block.shape = solid


static func touching(rows: Array, a: Vector3, b: Vector3, c: Vector3) -> Array:
	var low := Vector2(minf(a.x,minf(b.x,c.x)),minf(a.z,minf(b.z,c.z)))
	var high := Vector2(maxf(a.x,maxf(b.x,c.x)),maxf(a.z,maxf(b.z,c.z)))
	return rows.filter(func(row): return row.at.clamp(low,high).distance_to(row.at)<row.reach)


static func clear(mesh: Mesh, rows: Array) -> ArrayMesh:
	var made := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var data := mesh.surface_get_arrays(i)
		var spots: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX] else PackedInt32Array(range(spots.size()))
		var kept := PackedInt32Array()
		var tangents = data[Mesh.ARRAY_TANGENT]
		for n in range(0,order.size(),3):
			var near := touching(rows,spots[order[n]],spots[order[n+1]],spots[order[n+2]])
			if near.is_empty():
				kept.append_array([order[n],order[n+1],order[n+2]])
				continue
			var corners := []
			for k in 3:
				var at := order[n+k]
				var corner := [spots[at]]
				for slot in KEPT:
					corner.append(data[slot][at] if data[slot] else null)
				corner.append(at)
				corners.append(corner)
			var parts := trim(corners,near)
			if parts.size()==1 and parts[0]==corners:
				kept.append_array([order[n],order[n+1],order[n+2]])
				continue
			for part in parts:
				for k in range(1,part.size()-1):
					if data[Mesh.ARRAY_TEX_UV2] and absf((part[k][4]-part[0][4]).cross(part[k+1][4]-part[0][4]))<1e-10:
						continue
					for corner in [part[0],part[k],part[k+1]]:
						kept.append(data[Mesh.ARRAY_VERTEX].size())
						data[Mesh.ARRAY_VERTEX].append(corner[0])
						for m in KEPT.size():
							if data[KEPT[m]]:
								data[KEPT[m]].append(corner[m+1])
						if tangents:
							for m in 4:
								data[Mesh.ARRAY_TANGENT].append(tangents[order[n]*4+m])
		data[Mesh.ARRAY_INDEX] = kept
		if kept.is_empty():
			data[Mesh.ARRAY_INDEX] = PackedInt32Array([0,0,0])
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		made.surface_set_material(i,mesh.surface_get_material(i))
	made.lightmap_size_hint = mesh.lightmap_size_hint
	return made


# What is left of a polygon outside every bed it touches.
static func trim(polygon: Array, rows: Array) -> Array:
	var left := [polygon]
	for row in rows:
		var next := []
		for shape in left:
			var inside: Array = shape
			var pieces := []
			for plane in row.planes:
				var halves := split(inside,plane[0],plane[1])
				if halves[1].size()>2:
					pieces.append(halves[1])
				inside = halves[0]
				if inside.size()<3:
					break
			# Nothing of it lay on the bed: hand it back uncut.
			next.append_array(pieces if inside.size()>2 else [shape])
		left = next
	return left


# [on the bed's side, beyond] of one edge.
static func split(shape: Array, normal: Vector2, far: float) -> Array:
	var near := []
	var out := []
	for i in shape.size():
		var a: Array = shape[i]
		var b: Array = shape[(i+1)%shape.size()]
		var da := normal.dot(Vector2(a[0].x,a[0].z))-far
		var db := normal.dot(Vector2(b[0].x,b[0].z))-far
		if da<=0:
			near.append(a)
		if da>=0:
			out.append(a)
		if (da<0 and db>0) or (da>0 and db<0):
			var t := da/(da-db)
			var cut := []
			for k in a.size():
				cut.append(a[k] if a[k]==null or a[k] is int else a[k].lerp(b[k],t))
			near.append(cut)
			out.append(cut)
	return [near,out]
