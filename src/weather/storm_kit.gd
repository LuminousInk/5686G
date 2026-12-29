class_name StormKit
extends RefCounted

# Small shapes the storm needs: a tumbleweed, a torn sheet of roofing, a sand drift, a soft puff.


# Dry stems bent round a ball, each a thin strip that tapers.
static func weed() -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 120:
		var turn := Basis(Vector3(dice.randfn(),dice.randfn(),dice.randfn()).normalized(),dice.randf()*TAU)
		var wide := dice.randf_range(.34,1.0)
		var from := dice.randf()*TAU
		var run := dice.randf_range(.8,2.4)
		var shade := dice.randf_range(.5,1.1)
		var last := []
		for s in 6:
			var a := from+run*s/5.0
			var at := turn*Vector3(cos(a)*wide,sin(a)*wide*.92,dice.randf_range(-.10,.10))
			var side := turn*Vector3(cos(a+.9),sin(a+.9),.7).normalized()*lerpf(.017,.005,s/5.0)
			var now := [at-side,at+side]
			if last:
				tool.set_color(Color(.45,.33,.19)*shade)
				for p in [last[0],last[1],now[0],last[1],now[1],now[0]]:
					tool.set_normal(at.normalized())
					tool.add_vertex(p)
			last = now
	var mesh := tool.commit()
	var straw := StandardMaterial3D.new()
	straw.vertex_color_use_as_albedo = true
	straw.vertex_color_is_srgb = true
	straw.cull_mode = BaseMaterial3D.CULL_DISABLED
	straw.roughness = 1
	mesh.surface_set_material(0,straw)
	return mesh


# Corrugated iron, a little bowed, one corner turned up where the screws let go.
static func sheet() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across := 44
	for y in 7:
		for x in across+1:
			var u := float(x)/across
			var v := y/6.0
			var lift := .035*sin(PI*v)+.16*pow(maxf(u+v-1.35,0),2)
			tool.set_uv(Vector2(u,v*2))
			tool.add_vertex(Vector3((u-.5)*.86,sin(u*TAU*11)*.011+lift,(v-.5)*2.1))
	for y in 6:
		for x in across:
			var i := y*(across+1)+x
			for n in [i,i+1,i+across+1,i+1,i+across+2,i+across+1]:
				tool.add_index(n)
	tool.generate_normals()
	var mesh := tool.commit()
	var rust := StandardMaterial3D.new()
	rust.albedo_color = Color("8d6a50")
	var art := "res://rendering/materials/iron_color.png"
	if ResourceLoader.exists(art):
		rust.albedo_texture = load(art)
		rust.albedo_color = Color("d9c3b0")
	rust.metallic = .35
	rust.roughness = .66
	rust.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0,rust)
	return mesh


# Sand banked on a wall at z = 0: steep where it leans, long and thin where it runs out. One metre each way before scaling.
static func drift() -> ArrayMesh:
	var rough := FastNoiseLite.new()
	rough.seed = 12
	rough.frequency = 1.9
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in 9:
		for x in 25:
			var u := x/24.0
			var v := z/8.0
			var ends := smoothstep(0,.3,u)*smoothstep(0,.22,1-u)
			var out := v*(.55+.45*ends)*(1+.35*rough.get_noise_2d(u*3,4))
			var high := pow(1-v,1.7)*ends*(.78+.55*rough.get_noise_2d(u*2.2,v))-.02*v
			tool.set_uv(Vector2(u*2,v))
			tool.add_vertex(Vector3(u-.5,high-.012,out))
	for z in 8:
		for x in 24:
			var i := z*25+x
			for n in [i,i+1,i+25,i+1,i+26,i+25]:
				tool.add_index(n)
	tool.generate_normals()
	return tool.commit()


static func puff() -> GradientTexture2D:
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(.5,.5)
	soft.fill_to = Vector2(1,.5)
	soft.width = 64
	soft.height = 64
	soft.gradient = Gradient.new()
	soft.gradient.offsets = PackedFloat32Array([0,.4,1])
	soft.gradient.colors = PackedColorArray([Color(1,1,1,.8),Color(1,1,1,.32),Color(1,1,1,0)])
	return soft


static func dust_paint(alpha: float, picture: Texture2D, billboard: bool) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color(.60,.38,.20,alpha)
	paint.vertex_color_use_as_albedo = true
	paint.albedo_texture = picture
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	if billboard:
		paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		paint.proximity_fade_enabled = true
		paint.proximity_fade_distance = .7
	return paint
