extends RefCounted

# A worn surfacing layer on the existing Terrain3D body. Intersect paint and
# asphalt with each eight-metre Terrain3D triangle. The height samples agree
# with Relief at the grid nodes. The engine splits the squares from a to d,
# while Relief.grade interpolates from b to c. Using grade inside the cell
# would put patches of road under the terrain or leave them in midair.
var stream
var sector: String
var host: Node3D
var mesh := SurfaceTool.new()
var cache := {}
var datum := Vector2.ZERO


func _init(site: Node3D, id: String) -> void:
	host = site
	sector = id
	stream = site.get_parent().get_parent()
	var p: Vector3 = site.get_parent().global_position
	datum = Vector2(p.x,p.z)
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)


func paint(points: Array, tone: String, height := .019) -> void:
	var rim := PackedVector2Array()
	var rect := Rect2(points[0][0],points[0][1],0,0)
	for pair in points:
		var p := Vector2(pair[0],pair[1])
		rim.append(p)
		rect = rect.expand(p)
	var corner := ((rect.position+datum)/8.).floor()*8.-datum
	for x in range(int(corner.x),ceili(rect.end.x),8):
		for z in range(int(corner.y),ceili(rect.end.y),8):
			var a := Vector2(x,z)
			var b := Vector2(x+8,z)
			var c := Vector2(x,z+8)
			var d := Vector2(x+8,z+8)
			var va: Vector3 = stream.location(sector,[x,height,z],cache)
			var vd: Vector3 = stream.location(sector,[x+8,height,z+8],cache)
			for k in [b,c]:
				var vk: Vector3 = stream.location(sector,[k.x,height,k.y],cache)
				var tri := PackedVector2Array([a,k,d])
				for poly in Geometry2D.intersect_polygons(rim,tri):
					var idx := Geometry2D.triangulate_polygon(poly)
					for i in idx:
						var q: Vector2 = poly[i]
						var uv := (q-a)/8.
						var v := va+(vk-va)*absf(uv.x-uv.y)+(vd-va)*minf(uv.x,uv.y)
						mesh.set_color(Color(tone))
						mesh.set_uv(Vector2(v.x,v.z)*.16)
						mesh.add_vertex(host.to_local(v))


func rect(x: float, z: float, w: float, d: float, color: String, lift := .029) -> void:
	paint([[x,z],[x+w,z],[x+w,z+d],[x,z+d]],color,lift)


func publish() -> void:
	mesh.generate_normals()
	mesh.generate_tangents()
	mesh.index()
	var paving := MeshInstance3D.new()
	paving.name = "Apron"
	paving.mesh = mesh.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = preload("res://rendering/materials/concrete_color.png")
	mat.normal_enabled = true
	mat.normal_scale = .32
	mat.normal_texture = preload("res://rendering/materials/concrete_normal.png")
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .88
	paving.material_override = mat
	paving.visibility_range_end = 190.
	paving.visibility_range_end_margin = 8.
	host.add_child(paving)
