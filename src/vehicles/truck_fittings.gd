extends RefCounted

# The yard truck carries a light rack, two bedrolls and a jerrycan.
# Lift the heavy pintle clear of the whole rack even at full depression.
const RISE := .32
const SOCKET := Vector3(0,2.225,-.62)
const TAIL := Vector3(.875,1.09,-2.628)
const OXIDE := Color("523e31")
const WELD := Color("8a6548")
const WEAR := Color("a29a83")
const IRON := Color("484847")
var barrel_rest: Vector3
var hood_rest: Vector3
static var prismatic: ImageTexture
var rear := StandardMaterial3D.new()
var brake_lights: Array[MeshInstance3D] = []
var headlights: Array[MeshInstance3D] = []
var spill := SpotLight3D.new()


func attach(body) -> void:
	barrel_rest = body.pitch.position
	body.roof.position.y += RISE
	pedestal(body)
	body.marks.HoodMount.position.y += .13
	hood_rest = body.marks.HoodMount.position
	for sign_x: float in [1.,-1.]:
		var lamp: Node3D = body.marks["TailL" if sign_x>0 else "TailR"]
		lamp.position = TAIL*Vector3(sign_x,1,1)
		lens(lamp,false)
		lens(body.marks["HeadlampL" if sign_x>0 else "HeadlampR"],true)
	# One small unshadowed pool for the entire tailgate.
	spill.position = Vector3(0,1.07,-2.81)
	spill.rotation.x = -.59
	spill.light_color = Color("ff3014")
	spill.spot_angle = 68
	spill.spot_range = 3.1
	spill.spot_attenuation = .5
	spill.light_bake_mode = Light3D.BAKE_DISABLED
	spill.light_volumetric_fog_energy = 0
	spill.distance_fade_enabled = true
	spill.distance_fade_begin = 16
	spill.distance_fade_length = 8
	spill.hide()
	body.add_child(spill)


# Turn a scalloped foot, two bands and a bearing in a single draw.
func pedestal(body) -> void:
	var rings := [
		[0.,.135,OXIDE],[.016,.135,WELD],[.02,.115,IRON],[.032,.11,WEAR],
		[.04,.11,IRON],[.06,.096,OXIDE],[.063,.096,WELD],[.068,.084,IRON],
		[.228,.076,OXIDE],[.236,.09,IRON],[.245,.09,WEAR],[.25,.082,IRON],
		[.26,.082,OXIDE],[.266,.112,IRON],[.29,.112,WELD],[.293,.102,IRON],
		[.305,.102,WEAR],[.308,.125,OXIDE],[RISE,.125,IRON]]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = .57
	material.metallic = .66
	surface.set_material(material)
	for i in rings.size():
		var band: Array = rings[i]
		for j in 20:
			var radius: float = band[1]*(1. if i!=3 or j%2 else .91)
			var normal := Vector3(cos(j*PI*.1),0,sin(j*PI*.1))
			var stain := sin(i*9.36+j*3.8)*.08+sin(j*2.72)*.11
			surface.set_color(Color(band[2]).darkened(stain))
			surface.set_normal(normal)
			surface.add_vertex(normal*radius+Vector3.UP*float(band[0]))
			if i:
				var a := 20*i+j
				var b := 20*i+(j+1)%20
				for index in [a-20,b-20,a,b-20,b,a]:
					surface.add_index(index)
	var mesh := MeshInstance3D.new()
	mesh.name = "Pintle"
	mesh.position = SOCKET
	mesh.mesh = surface.commit()
	mesh.layers |= Visuals.BOUNCED
	body.add_child(mesh)


# A moulded lens has narrow rows of concentric prisms. Reuse one
# greyscale strip on the two headlamps and both brake lights.
static func prisms() -> ImageTexture:
	if not prismatic:
		var image := Image.create(32,96,false,Image.FORMAT_RGB8)
		for y in 96:
			var facet := .89+.10*sin(y*PI/4)
			for x in 32:
				var strength := facet*(.91+.09*cos(x*PI/2))
				image.set_pixel(x,y,Color(strength,strength,strength))
		image.generate_mipmaps()
		prismatic = ImageTexture.create_from_image(image)
	return prismatic


func lens(mark: Node3D, front: bool) -> void:
	var lamp := MeshInstance3D.new()
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new() if front else rear
	material.roughness = .27
	material.emission_enabled = true
	material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	material.emission_texture = prisms()
	if front:
		# Seat the glowing glass behind the cage, clear of the rusty bars.
		var glass := SphereMesh.new()
		glass.radial_segments = 16
		glass.rings = 6
		material.albedo_color = Color("c59456")
		material.emission = Color("ffde99")
		material.emission_energy_multiplier = 1.3
		glass.material = material
		lamp.mesh = glass
		lamp.scale = Vector3(.177,.177,.024)
		lamp.position.z = -.007
		headlights.append(lamp)
	else:
		var glass := BoxMesh.new()
		glass.size = Vector3(.056,.188,.008)
		material.albedo_color = Color("6e0c02")
		material.emission = Color("ff1302")
		glass.material = material
		lamp.mesh = glass
		brake_lights.append(lamp)
	lamp.hide()
	mark.add_child(lamp)


func head(on: bool) -> void:
	for lamp in headlights:
		lamp.visible = on


func tail(level: int) -> void:
	rear.emission_energy_multiplier = 1.04 if level==2 else .19
	for lamp in brake_lights:
		lamp.visible = level>0
	spill.visible = level>0
	spill.light_energy = 1.15 if level==2 else .24


func aim(body, kick: Vector2, hood: Vector3) -> void:
	# Recoil carries the visible barrel, its muzzle lamp and any installed kit.
	body.pitch.position = barrel_rest-body.pitch.basis.z*kick.x*.064
	var mount: Node3D = body.marks.HoodMount
	mount.basis = Basis.looking_at(hood,Vector3.UP,true)
	mount.position = hood_rest-hood*kick.y*.05
