extends RefCounted

# Shared cut lengths and materials. Dimensions are in metres, at the hinge or
# center of each fitting. Handheld props use the same finishes as the shed.
const IRON := "3b4140"
const TRIM := "b08c56"
const DUST := "928367"
const OAK := "8d5b36"
const LEATHER := "55362a"
const GREEN := "44554d"
const CANVAS := "b4a481"
const RED := "9c392e"
const IVORY := "e7dfbd"
const STEEL := "828988"
const COPPER := "b47745"
const OVERALL := "304246"
const DARK := "252622"
const ROPE := "9f8460"
const LENS := "ffbd60"
const KIT := "res://first_watch/kit/"
const FACE := preload("res://first_watch/art/barlow-condensed-700.ttf")
const CONTACT = preload("res://first_watch/stage/contact.gdshader")
var surfaces := {}
var cuts := {}


func pivot(parent: Node, title: String, at := Vector3.ZERO, yaw := 0.) -> Node3D:
	var root := Node3D.new()
	root.position = at
	root.name = title
	root.rotation.y = yaw
	parent.add_child(root)
	return root


func prop(parent: Node, title: String, at := Vector3.ZERO, yaw := 0., factor := 1.) -> Node3D:
	var model: Node3D = load(KIT+title+".glb").instantiate()
	model.position = at
	model.rotation.y = yaw
	model.scale = Vector3.ONE*factor
	parent.add_child(model)
	for part in model.find_children("*","MeshInstance3D",true,false):
		part.visibility_range_end = 110
	return model


func finish(code: String, metal := .0, glow := .0) -> StandardMaterial3D:
	var id := [code,metal,glow]
	if not surfaces.has(id):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(code)
		mat.metallic = metal
		mat.roughness = .84-.48*metal
		mat.metallic_specular = .24+metal*.24
		if glow>0:
			mat.emission_enabled = true
			mat.emission = Color(code)
			mat.emission_energy_multiplier = glow
		surfaces[id] = mat
	return surfaces[id]


func mount(parent: Node, mesh: Mesh, at: Vector3, mat: Material, casts := true) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = mat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end = 82
	parent.add_child(part)
	return part


func block(parent: Node, at: Vector3, span: Vector3, color: String, metal := .0, bevel := .0) -> MeshInstance3D:
	var key := [span,bevel]
	if not cuts.has(key):
		if bevel>0:
			cuts[key] = round_box(span,bevel)
		else:
			var face := BoxMesh.new()
			face.size = span
			cuts[key] = face
	return mount(parent,cuts[key],at,finish(color,metal))


func round_box(span: Vector3, radius: float) -> ArrayMesh:
	var surf := SurfaceTool.new()
	surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge := span*.5
	radius = minf(radius,edge[edge.min_axis_index()]*.94)
	var inner := edge-Vector3.ONE*radius
	for axis in 3:
		var a := (axis+1)%3
		var b := (axis+2)%3
		for side in [-1.,1.]:
			var base := (axis*2+int(side>0))*16
			for j in 4:
				for i in 4:
					var p := Vector3.ZERO
					p[axis] = side*edge[axis]
					p[a] = side*[-edge[a],-inner[a],inner[a],edge[a]][i]
					p[b] = [-edge[b],-inner[b],inner[b],edge[b]][j]
					var near := p.clamp(-inner,inner)
					var normal := (p-near).normalized()
					surf.set_normal(normal)
					surf.set_uv(Vector2(float(i),float(j))/3)
					surf.add_vertex(near+normal*radius)
					if i and j:
						var n := base+j*4+i
						for z in [-5,-1,0,-5,0,-4]:
							surf.add_index(n+z)
	return surf.commit()


func tube(parent: Node, a: Vector3, b: Vector3, radius: float, color: String, metal := .0, top := 1., glow := .0) -> MeshInstance3D:
	var delta := b-a
	var length := maxf(.00001,delta.length())
	var key := [radius,length,top]
	if not cuts.has(key):
		var cylinder := CylinderMesh.new()
		cylinder.bottom_radius = radius
		cylinder.top_radius = radius*top
		cylinder.height = length
		cylinder.radial_segments = 12 if radius<.055 else 24
		cylinder.rings = 1
		cuts[key] = cylinder
	var body := mount(parent,cuts[key],(a+b)*.5,finish(color,metal,glow),glow<=0)
	if delta.length_squared()>.000000001:
		body.quaternion = Quaternion(Vector3.UP,delta.normalized())
	return body


func ball(parent: Node, at: Vector3, span: Vector3, color: String, metal := .0, glow := .0) -> MeshInstance3D:
	if not cuts.has("round"):
		var dot := SphereMesh.new()
		dot.radial_segments = 16
		dot.rings = 8
		cuts.round = dot
	var thing := mount(parent,cuts.round,at,finish(color,metal,glow),glow<=0)
	thing.scale = span
	return thing


func solid(parent: Node, at: Vector3, span: Vector3, post := "", yaw := 0.) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	if post:
		body.set_meta("camp",post)
	body.rotation.y = yaw
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = span
	hit.shape = shape
	body.add_child(hit)
	parent.add_child(body)
	return body


func shadow(parent: Node, at: Vector3, width: float, depth: float, opacity := .48) -> MeshInstance3D:
	if not cuts.has("disc"):
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE
		cuts.disc = plane
	if not surfaces.has(opacity):
		var shaded := ShaderMaterial.new()
		shaded.shader = CONTACT
		shaded.set_shader_parameter("opacity",opacity)
		surfaces[opacity] = shaded
	var decal := mount(parent,cuts.disc,at+Vector3.UP*.024,surfaces[opacity],false)
	decal.scale = Vector3(width,1,depth)
	return decal


func words(parent: Node, at: Vector3, title: String, height: float, pigment := IVORY, yaw := .0) -> Label3D:
	var tag := Label3D.new()
	tag.text = title
	tag.font = FACE
	tag.font_size = 64
	tag.outline_size = 0
	tag.pixel_size = height/46.
	tag.shaded = true
	tag.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	tag.position = at
	tag.rotation.y = yaw
	tag.modulate = Color(pigment)
	tag.visibility_range_end = 30
	parent.add_child(tag)
	return tag


func lamp(parent: Node, at: Vector3, tint: String, strength: float, reach: float, casts := false) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_energy = strength
	light.light_color = Color(tint)
	light.light_volumetric_fog_energy = .37
	light.light_specular = .72
	light.omni_range = reach
	light.omni_attenuation = 1.27
	light.shadow_enabled = casts
	light.distance_fade_enabled = true
	light.distance_fade_begin = 26
	light.distance_fade_shadow = 10
	light.distance_fade_length = 10
	parent.add_child(light)
	return light


func lantern(parent: Node3D, at: Vector3, light := 0.) -> Node3D:
	var base := pivot(parent,"StormLantern",at)
	tube(base,Vector3.ZERO,Vector3.UP*.046,.082,IRON,.64,.76)
	tube(base,Vector3.UP*.042,Vector3.UP*.06,.068,TRIM,.7,.84)
	tube(base,Vector3.UP*.058,Vector3.UP*.193,.052,"ffcd77",0,.79,3.8)
	tube(base,Vector3.UP*.193,Vector3.UP*.219,.068,IRON,.56,.64)
	tube(base,Vector3.UP*.215,Vector3.UP*.25,.037,IRON,.43)
	for side in [-1.,1.]:
		tube(base,Vector3(.054*side,.047,0),Vector3(.054*side,.21,0),.006,STEEL,.7)
		tube(base,Vector3(.054*side,.21,0),Vector3(0,.316,0),.004,TRIM,.75)
	if light>0:
		lamp(base,Vector3(0,.16,0),LENS,light,3.8)
	return base


func sag(parent: Node, a: Vector3, b: Vector3, drop: float, radius: float, color: String) -> void:
	var previous := a
	for i in range(1,10):
		var u := i/9.
		var p := a.lerp(b,u)+Vector3.DOWN*drop*4*u*(1-u)
		tube(parent,previous,p,radius,color)
		previous = p
