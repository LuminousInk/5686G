extends RefCounted

# A column is anchored at grade. A long buried skirt follows steep terrain
# without leaving a seam between the cliff mesh and the collision lattice.
static var surface: ShaderMaterial
static var variants := {}


static func material() -> Material:
	if not surface:
		surface = ShaderMaterial.new()
		surface.shader = preload("res://world/sediment.gdshader")
		surface.set_shader_parameter("escarpment",preload("res://world/materials/rock023_alb_ht.webp"))
		surface.set_shader_parameter("relief",preload("res://world/materials/rock023_nrm_rgh.webp"))
		surface.set_shader_parameter("ferric",preload("res://rendering/materials/soil_color.png"))
		for layer in ["rock_face_03","sandstone_cracks","dry_riverbed_rock"]:
			var file: String = "res://world/materials/"+layer
			surface.set_shader_parameter(layer,load(file+"_height.webp"))
			surface.set_shader_parameter(layer+"_n",load(file+"_normal.webp"))
	return surface


static func build(id: int, small := false) -> ArrayMesh:
	var key := id+int(small)*1000
	if variants.has(key):
		return variants[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 643663+id*94511
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 8 if small else 18
	var widths := PackedFloat32Array()
	var tilt := Vector2(rng.randf_range(-.15,.11),rng.randf_range(-.095,.14))
	var axis := Vector2(rng.randf_range(-.11,.09),rng.randf_range(-.12,.13))
	var outline := PackedVector2Array()
	var power := rng.randf_range(.39,.85)
	for i in n:
		var a := (i+rng.randf_range(-.18,.18))*TAU/n
		var u := Vector2(cos(a),sin(a))
		var off := u.sign()*Vector2(pow(absf(u.x),power),pow(absf(u.y),power))
		outline.append(off*rng.randf_range(.82,1.09))
		widths.append(rng.randf_range(.82,1.0))
	var levels := [[-1.12,1.09],[.06,1.12],[.44,.90],[.79,.76],[.96,.55]]
	if not small:
		levels = [[-2.5,1.02],[-.07,1.04],[.19,.96],[.28,.94],[.30,1.02],[.36,.97],
			[.57,.84],[.64,.78],[.68,.85],[.78,.83],[.8,.87],[.94,.84],[.99,.67]]
	var last := PackedVector3Array()
	for row in levels:
		var ring := PackedVector3Array()
		var h: float = row[0]
		if not small and h>0. and h<.95:
			h = pow(h,.7+.1*id)
		var w: float = row[1]
		for i in n:
			var v := outline[i]*(w*rng.randf_range(.951,1.049))+axis*h
			var k := h+tilt.dot(v)*.44+(widths[i]-.91)*.18
			ring.append(Vector3(v.x,k,v.y))
		if not last.is_empty():
			for i in n:
				var j := (i+1)%n
				var tint := widths[i]*(.83 if h<.25 else 1.)
				tri(st,last[i],last[j],ring[i],tint)
				tri(st,last[j],ring[j],ring[i],tint)
		last = ring
	for i in n:
		tri(st,last[i],last[(i+1)%n],Vector3(axis.x,1.,axis.y),1.)
	var mesh := st.commit()
	mesh.surface_set_material(0,material())
	variants[key] = mesh
	return mesh


static func tri(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,shade: float) -> void:
	st.set_normal((c-a).cross(b-a).normalized())
	st.set_color(Color(shade,1.,1.))
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


