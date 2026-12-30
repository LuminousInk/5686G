extends RefCounted

# Small solids are baked together per assembly. Keeping a consistent face
# orientation gives the normal-mapped metal true edges in raking light.
var triangles := SurfaceTool.new()
var count := 0
var skin := ShaderMaterial.new()


func _init() -> void:
	triangles.begin(Mesh.PRIMITIVE_TRIANGLES)
	skin.shader = preload("fittings.gdshader")
	skin.set_shader_parameter("iron", preload("maps/rusty_metal_04_diff_1k.jpg"))
	skin.set_shader_parameter("surface", preload("maps/rusty_metal_04_nor_gl_1k.jpg"))
	skin.set_shader_parameter("wash", preload("res://world/materials/wash.png"))


func finish(id: String, shadows := true) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = id
	piece.mesh = triangles.commit()
	triangles.clear()
	piece.material_override = skin
	piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if not shadows:
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return piece


func sheet(color: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var u := b - a
	var v := d - a
	var normal := u.cross(v).normalized()
	triangles.set_color(color)
	triangles.set_normal(normal)
	triangles.set_uv(Vector2.ZERO)
	triangles.add_vertex(a)
	triangles.set_uv(Vector2(u.length(), 0.))
	triangles.add_vertex(b)
	triangles.set_uv(Vector2(u.length(), v.length()))
	triangles.add_vertex(c)
	triangles.set_uv(Vector2(0., v.length()))
	triangles.add_vertex(d)
	for i in [0,2,1,0,3,2]:
		triangles.add_index(count + i)
	count += 4


func plate(color: Color, p: Vector3, x: Vector3, y: Vector3) -> void:
	sheet(color, p - x - y, p + x - y, p + x + y, p - x + y)


func block(color: Color, center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var u := basis.x * size.x * .5
	var v := basis.y * size.y * .5
	var w := basis.z * size.z * .5
	plate(color, center + w, u, v)
	plate(color, center - w, -u, v)
	plate(color, center + u, v, w)
	plate(color, center - u, -v, w)
	plate(color, center + v, w, u)
	plate(color, center - v, -w, u)


func beam(color: Color, a: Vector3, b: Vector3, width: float, height := -.1) -> void:
	var z := (b - a).normalized()
	var up := Vector3.RIGHT if absf(z.y) > .995 else Vector3.UP
	var x := up.cross(z).normalized()
	block(color, .5 * (a + b), Vector3(width, width if height < 0. else height, a.distance_to(b)), Basis(x,z.cross(x),z))


func pipe(color: Color, a: Vector3, b: Vector3, radius: float, end_radius := -1., sides := 10) -> void:
	var z := (b - a).normalized()
	var up := Vector3.RIGHT if absf(z.y) > .995 else Vector3.UP
	var x := up.cross(z).normalized()
	var y := z.cross(x)
	var top := radius if end_radius < 0. else end_radius
	var last := x
	for i in sides:
		var angle := TAU * (i + 1.) / sides
		var next := x * cos(angle) + y * sin(angle)
		sheet(color, a + last * radius, a + next * radius, b + next * top, b + last * top)
		last = next


func cable(color: Color, a: Vector3, b: Vector3, sag: float, width: float) -> void:
	var last := a
	for i in 8:
		var t := (i + 1.) / 8.
		var next := a.lerp(b, t) - Vector3.UP * (sag * 4. * t * (1. - t))
		beam(color, last, next, width)
		last = next


func letters(color: Color, word: String, center: Vector3, basis: Basis, width: float, height: float) -> void:
	var text := TextMesh.new()
	text.font = ThemeDB.fallback_font
	text.font_size = 96
	text.text = word
	text.depth = .016
	text.curve_step = 1.7
	var box := text.get_aabb()
	if box.size.x <= .0 or box.size.y <= .0:
		return
	var faces := text.get_faces()
	triangles.set_color(color)
	triangles.set_uv(Vector2.ZERO)
	var size := Vector3(width / box.size.x, height / box.size.y, 1.)
	for i in range(0, faces.size(), 3):
		var a := basis * ((faces[i] - box.get_center()) * size)
		var b := basis * ((faces[i + 1] - box.get_center()) * size)
		var c := basis * ((faces[i + 2] - box.get_center()) * size)
		triangles.set_normal((c - a).cross(b - a).normalized())
		triangles.add_vertex(center + a)
		triangles.add_vertex(center + b)
		triangles.add_vertex(center + c)
		for n in 3:
			triangles.add_index(count + n)
		count += 3
