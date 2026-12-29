extends RefCounted

# A flat grid the shell shader bends into the front. 7,040 triangles.
const ACROSS := 160
const HIGH := 22


static func build() -> ArrayMesh:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	for y in HIGH+1:
		for x in ACROSS+1:
			var uv := Vector2(float(x)/ACROSS,float(y)/HIGH)
			points.append(Vector3(uv.x-.5,uv.y,0))
			uvs.append(uv)
			if x<ACROSS and y<HIGH:
				var i := y*(ACROSS+1)+x
				order.append_array([i,i+1,i+ACROSS+1,i+1,i+ACROSS+2,i+ACROSS+1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
