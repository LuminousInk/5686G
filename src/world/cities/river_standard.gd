extends RefCounted

# The pole is the pivot. Pleats and torn hems are geometry so the same
# silhouettes and insignia survive the mobile scene export.
const WIDTH := 29
const LENGTH := 24
const CREST := preload("res://world/cities/ashen_order.svg")
static var cloth: StandardMaterial3D
static var shapes := {}


static func make(variant: int) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 225+variant*7157
	for row in LENGTH+1:
		var v := float(row)/LENGTH
		for col in WIDTH+1:
			var u := float(col)/WIDTH
			var a := u*2.-1.
			var seams := sin(19.*u+v*1.4+variant*2.1)+.45*cos(34.*u-1.6*v)
			var lip := 1.-.17*(1.-absf(a))-.1*fposmod(17.*col+variant,8.)/8.
			if posmod(col*11-variant,19)==4:
				lip -= .21
			var y := -v*(1.-(1.-lip)*pow(v,4.))-.016*(1.-a*a)
			var x := a*.5+.034*sin(4.*v+variant)*v
			var z := .032*seams+.086*v*sin(5.8*v+2.8*u+variant)-v*.036
			var faded := clampf(.78+.14*seams-.28*v*v+rng.randf_range(-.11,.12),.21,1.)
			tool.set_color(Color(faded,.96*faded,.89*faded))
			tool.set_uv(Vector2(u,-y))
			tool.add_vertex(Vector3(x,y,z))
	for j in LENGTH:
		for i in WIDTH:
			if j>6 and ((i+j*93+variant*19)%173==9 or j>=LENGTH-3 and i%17==12):
				continue
			var p := j*(WIDTH+1)+i
			for step: int in [0,1,WIDTH+1,1,WIDTH+2,WIDTH+1]:
				tool.add_index(p+step)
	tool.generate_normals()
	return tool.commit()


static func hang(parent: Node3D,top: Vector3,yaw: float,width: float,height: float,variant: int) -> void:
	if not cloth:
		cloth = StandardMaterial3D.new()
		cloth.albedo_texture = CREST
		cloth.vertex_color_use_as_albedo = true
		cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
		cloth.roughness = .95
		cloth.texture_repeat = false
		cloth.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var style := posmod(variant,5)
	if not shapes.has(style):
		shapes[style] = make(style)
	var banner := MeshInstance3D.new()
	banner.name = "OrderOfTheAshenRose"
	banner.mesh = shapes[style]
	banner.material_override = cloth
	banner.transform = Transform3D(Basis(Vector3.UP,yaw).scaled_local(Vector3(width,height,width)),top)
	banner.visibility_range_end = 282.
	banner.visibility_range_end_margin = 24.
	parent.add_child(banner)


static func post(root: Node3D,slot: String) -> void:
	var block := (int(slot.get_slice("_",2))-1)/4
	match block:
		0:
			hang(root,Vector3(-6.68,10.62,-6.38),PI,2.96,6.71,2)
			hang(root,Vector3(6.68,10.62,-6.38),PI,2.96,7.66,1)
		1: hang(root,Vector3(8.18,10.78,2.7),-1.22,3.09,8.7,3)
		3: hang(root,Vector3(-8.12,13.18,-1.86),1.08,3.66,9.32,4)
		4:
			hang(root,Vector3(-5.43,10.61,1.82),.09,2.39,6.72,2)
			hang(root,Vector3(5.43,10.61,1.82),-.126,2.39,6.23,0)
		5:
			hang(root,Vector3(-6.36,11.47,6.42),.14,3.12,7.89,1)
			hang(root,Vector3(6.36,11.47,6.42),-.14,3.12,7.1,4)
