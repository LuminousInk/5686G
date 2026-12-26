extends "res://world/highway.gd"

# The east throat has two tracks. The southern line leaves the west lead.
const STEEL := Color("90857a")
const BED := Color("584b41")
var tracks := 1


func section(parent: Node3D, cell: int, span: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ties: Array[Transform3D] = []
	var faces := PackedVector3Array()
	var right := samples[0].direction_to(samples[1]).cross(Vector3.UP).normalized()
	var carry := .25
	var width := 3.2 if tracks==2 else 1.2
	for i in range(samples.size()-1):
		var a := samples[i]
		var b := samples[i+1]
		var next := a.direction_to(samples[mini(i+2,samples.size()-1)]).cross(Vector3.UP).normalized()
		var distance := a.distance_to(b)
		if floori(-a.z/span)==cell:
			ribbon(st,a,b,right,next,-width,width,BED,.013)
			for side in [-1,1]:
				var offset: float = side*width
				var u: Vector3 = a+right*offset
				var v: Vector3 = b+next*offset
				st.set_color(BED)
				for pt in [u,v,u-Vector3.UP*.55,v,v-Vector3.UP*.55,u-Vector3.UP*.55]:
					st.add_vertex(pt+Vector3.UP*.013)
			for pt in [a-right*width,b-next*width,a+right*width,a+right*width,b-next*width,b+next*width]:
				faces.append(pt+Vector3.UP*.014)
			for track in tracks:
				var x := 4.0*track-2.0*(tracks-1)
				for side in [-.57,.57]:
					var mid: float = x+side
					ribbon(st,a,b,right,next,mid-.041,mid+.041,STEEL,.155)
					for edge in [mid-.041,mid+.041]:
						var u: Vector3 = a+right*edge
						var v: Vector3 = b+next*edge
						st.set_color(Color("573c2a"))
						for pt in [u,v,u+Vector3.UP*.105,v,v+Vector3.UP*.105,u+Vector3.UP*.105]:
							st.add_vertex(pt+Vector3.UP*.05)
				var s := carry
				while s<distance:
					var w := right.lerp(next,s/distance).normalized()
					var p := a.lerp(b,s/distance)+w*x+Vector3.UP*.044
					ties.append(Transform3D(Basis(w,Vector3.UP,w.cross(Vector3.UP)),p))
					s += .64
		carry = fposmod(carry-distance,.64)
		right = next
	if faces.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = name+"Track"
	parent.add_child(body)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	var rails := MeshInstance3D.new()
	rails.mesh = st.commit()
	rails.material_override = asphalt
	body.add_child(rails)
	var timber := BoxMesh.new()
	timber.size = Vector3(1.98,.057,.2)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("39281e")
	timber.material = wood
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = timber
	batch.instance_count = ties.size()
	for i in ties.size():
		batch.set_instance_transform(i,ties[i])
	var sleepers := MultiMeshInstance3D.new()
	sleepers.multimesh = batch
	sleepers.visibility_range_end = 290
	body.add_child(sleepers)
