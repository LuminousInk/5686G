class_name TruckMarks
extends MeshInstance3D

# Skid marks as four joined ribbons in one draw call. Each piece starts on the edge where the last one ended.
const COUNT := 110
const FADE := 24
const STEP := .3
static var tread: ImageTexture
var car
var cursor := 0
var full := false
var dirty := false
var points := PackedVector3Array()
var normals := PackedVector3Array()
var grain := PackedVector2Array()
var tints := PackedColorArray()
var order := PackedInt32Array()
var dark := PackedFloat32Array()
var tails := [{},{},{},{}]
var sheet := ArrayMesh.new()
var rubber := StandardMaterial3D.new()


func setup(vehicle) -> void:
	car = vehicle
	if not car.measured_fit.is_empty():
		tails.clear()
		for i in car.wheels.size():
			tails.append({})
	for list in [points,normals,grain,tints,dark]:
		list.resize(COUNT*4)
	normals.fill(Vector3.UP)
	for i in COUNT:
		for corner: int in [0,1,2,2,1,3]:
			order.append(i*4+corner)
	rubber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rubber.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rubber.cull_mode = BaseMaterial3D.CULL_DISABLED
	rubber.vertex_color_use_as_albedo = true
	rubber.vertex_color_is_srgb = true
	rubber.albedo_texture = pattern()
	rubber.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	rubber.render_priority = -1
	mesh = sheet
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE*-20000,Vector3.ONE*40000)


# Soft shoulders, four smeared ribs and broken lugs. It repeats along the ribbon without a seam.
static func pattern() -> ImageTexture:
	if tread:
		return tread
	var noise := FastNoiseLite.new()
	noise.frequency = .09
	var picture := Image.create(64,128,false,Image.FORMAT_RGBA8)
	for y in 128:
		var turn := TAU*y/128
		for x in 64:
			var u := (x+.5)/64
			var side := smoothstep(0,.16,minf(u,1-u))
			var rib := .62+.38*smoothstep(-.5,.1,cos(TAU*u*4+PI))
			var lug := .74+.26*smoothstep(-.3,.3,sin(turn*4+(PI if u>.5 else 0.0)+absf(u-.5)*5))
			var worn := .8+.4*noise.get_noise_3d(x,cos(turn)*20,sin(turn)*20)
			picture.set_pixel(x,y,Color(1,1,1,clampf(side*rib*lug*worn,0,1)))
	picture.generate_mipmaps()
	tread = ImageTexture.create_from_image(picture)
	return tread


func skid(i: int, wheel: TruckWheel) -> void:
	if not wheel.grounded or wheel.slip<1.6 or car.freeze:
		lift(i)
		return
	var at := wheel.point+wheel.normal*.022
	var tail: Dictionary = tails[i]
	if tail.is_empty():
		tails[i] = {"at":at,"run":0.0,"dark":0.0}
		return
	var way: Vector3 = at-tail.at
	var far := way.length()
	if far<STEP:
		return
	if far>3:
		lift(i)
		return
	var across: Vector3 = wheel.normal.cross(way/far).normalized()*car.spec.axles.width*.44
	if not tail.has("left"):
		tail.left = tail.at+across
		tail.right = tail.at-across
	var loose: float = car.spec.surfaces[wheel.surface].loose
	var shade := clampf(wheel.slip/7,.24,.72)*(1-loose*.45)
	var p := cursor*4
	var v: float = tail.run/.62
	points[p] = tail.left
	points[p+1] = tail.right
	points[p+2] = at+across
	points[p+3] = at-across
	for k in 4:
		normals[p+k] = wheel.normal
		grain[p+k] = Vector2(k%2,v if k<2 else v+far/.62)
		dark[p+k] = tail.dark if k<2 else shade
	tails[i] = {"at":at,"left":at+across,"right":at-across,"run":tail.run+far,"dark":shade,"piece":cursor}
	cursor = (cursor+1)%COUNT
	full = full or cursor==0
	dirty = true


# Let the end of a mark trail off rather than stop at a hard edge.
func lift(i: int) -> void:
	var tail: Dictionary = tails[i]
	if tail.has("piece"):
		dark[tail.piece*4+2] = 0
		dark[tail.piece*4+3] = 0
		dirty = true
	tails[i] = {}


func flush() -> void:
	if not dirty:
		return
	dirty = false
	for i in COUNT:
		# The oldest pieces thin out before their place is needed again.
		var age := minf(1,float((i-cursor+COUNT)%COUNT)/FADE) if full else 1.0
		for k in 4:
			tints[i*4+k] = Color(.1,.08,.06,dark[i*4+k]*age)
	var rows := []
	rows.resize(Mesh.ARRAY_MAX)
	rows[Mesh.ARRAY_VERTEX] = points
	rows[Mesh.ARRAY_NORMAL] = normals
	rows[Mesh.ARRAY_TEX_UV] = grain
	rows[Mesh.ARRAY_COLOR] = tints
	rows[Mesh.ARRAY_INDEX] = order
	sheet.clear_surfaces()
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rows)
	sheet.surface_set_material(0,rubber)
