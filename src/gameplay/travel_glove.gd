extends RefCounted

# Seamed leather, a weathered wrist strap and a ribbed canvas cuff for the
# first-person lens. The stations are millimetres from the hand's grip point.
const HIDE := Color("403229")
const GRAIN := Color("49372c")
const FELT := Color("272321")
const PIPING := Color("856347")
const BRASS := Color("af8350")
const CLOTH := Color("464538")
const SIDES := 24
var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()



# Local triplanar grain stays in the leather as the camera and wrist turn.
static var grain: NoiseTexture2D
static var relief: NoiseTexture2D


static func finish(paint: StandardMaterial3D) -> void:
	if not grain:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.seed = 25911
		noise.frequency = .28
		noise.fractal_octaves = 4
		noise.fractal_gain = .6
		grain = NoiseTexture2D.new()
		grain.width = 256
		grain.height = 256
		grain.seamless = true
		grain.color_ramp = Gradient.new()
		grain.color_ramp.colors = PackedColorArray([Color("665748"),Color("dad4cb"),Color("fffdfa")])
		grain.color_ramp.offsets = PackedFloat32Array([.15,.54,.82])
		grain.noise = noise
		relief = NoiseTexture2D.new()
		relief.width = 256
		relief.height = 256
		relief.seamless = true
		relief.as_normal_map = true
		relief.bump_strength = 1.4
		relief.noise = noise
	paint.uv1_triplanar = true
	paint.uv1_triplanar_sharpness = 6.
	paint.uv1_scale = Vector3.ONE*11.
	paint.albedo_texture = grain
	paint.normal_enabled = true
	paint.normal_texture = relief
	paint.normal_scale = .37


func attach(root: Node3D,center: Vector3,support: bool) -> void:
	if support:
		forehand()
	else:
		palm()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.albedo_color = Color("ab9c8f")
	paint.vertex_color_is_srgb = false
	finish(paint)
	paint.roughness = .69
	paint.metallic_specular = .28
	var hand := MeshInstance3D.new()
	hand.name = "RoadGlove"
	hand.mesh = mesh
	hand.material_override = paint
	hand.position = center
	root.add_child(hand)


func palm() -> void:
	loft([[0,-5,-6,12,23],[13,0,5,24,38],[9,-1,23,33,42],
		[10,-5,38,33,40],[11,-10,47,32,35],[15,-18,55,24,29]],HIDE)
	for i: int in 3:
		var y := 6.-17.*i
		var z := i*3.
		var width := 10.1-.5*i
		loft([[19,y,21+z,11,12],[25,y,7+z,11,12],[21,y,-12+z,width,10],
			[13,y,-23+z,width,10],[-8,y,-25+z,width,10],
			[-20,y,-20+z,9,9],[-22,y,-10+z,8,8],[-22,y,-4+z,2,2]],GRAIN,Vector3.UP)
	# Index finger and thumb have different paths. The thumb crosses the
	# palm and curls towards the first knuckle on the visible side.
	loft([[18,22,22,11,13],[28,24,1,12,12],[26,26,-19,10,11],
		[18,27,-33,10,10],[1,27,-37,9,9],[-9,26,-36,8,8],[-14,24,-33,2,2]],HIDE,Vector3.UP)
	loft([[2,-10,43,14,15],[-10,2,38,20,21],[-22,9,27,17,19],
		[-26,18,10,13,15],[-26,21,-8,12,13],[-25,23,-20,10,11],
		[-22,22,-28,6,7],[-21,21,-29,1,1]],GRAIN,Vector3.UP)
	loft([[-27,2,40,.9,.9],[-36,10,28,1.4,1.4],[-39,18,12,1.5,1.5],
		[-38,21,-7,1.1,1.1],[-35,23,-20,.8,.8]],PIPING,Vector3.UP)
	# Padded knuckle guard with two rolled edges and waxed stitches.
	loft([[9,27,19,17,7],[11,26,32,27,14],[10,21,46,24,14],
		[8,19,56,21,8],[7,14,62,17,4]],FELT)
	var path := [[-27,9,39,1,1],[-22,14,44,2,2],[-13,20,46,2,2],
		[-6,21,51,2,2],[0,20,56,1,1],[6,18,59,.1,.1]]
	loft(path,PIPING,Vector3.UP)
	loft([[-11,24,28,1.5,1.5],[-9,31,32,2.,2.],[-5,33,41,2.,2.],
		[1,29,51,2.,2.],[7,23,58,1.,1.]],GRAIN,Vector3.UP)
	for i: int in 6:
		var t := .12+i*.145
		var y := 19.+14.*cos(t*1.72)
		var z := 35.+t*26.
		loft([[-4.+t*15.,y,z,.75,.75],[-3.+t*15.,y-1.,z+2.,.76,.76]],PIPING)
	loft([[9,-4,37,33,36],[13,-15,55,36,35],[18,-22,70,37,34],
		[20,-31,86,34,31],[22,-37,96,27,27]],FELT)
	cuff(Vector3(18,-21,68),Vector3(.25,-.43,.87).normalized())


func forehand() -> void:
	# The supporting left hand cradles the longer profiles from underneath.
	loft([[-8,-7,-55,12,5],[-5,-6,-48,30,15],[-3,-5,-28,40,21],
		[0,-7,12,41,20],[-4,-9,40,36,21],[-12,-12,60,23,14]],HIDE)
	for i: int in 4:
		var z := i*19.-33.
		loft([[-21,-6,z,13,12],[9,-2,z,12,12],[28,5,z,11,11],
			[37,23,z,11,10],[37,40-i*2,z,10,9],[34,48-i*2,z,4,6],
			[33,49-i*2,z,1,1]],GRAIN,Vector3.BACK)
	loft([[-8,-6,49,16,14],[-27,6,39,19,18],[-40,23,26,16,16],
		[-44,34,7,13,14],[-44,47,-9,12,12],[-42,50,-19,7,9],
		[-40,50,-25,1,2]],GRAIN,Vector3.UP)
	loft([[-30,0,49,1,1],[-49,13,34,1.7,1.7],[-57,31,10,1.55,1.55],
		[-56,43,-6,1.25,1.25],[-53,50,-16,1,1]],PIPING,Vector3.UP)
	loft([[6,-9,15,27,15],[-6,-12,33,35,22],[-28,-20,55,36,31],
		[-49,-33,70,32,27]],FELT)
	cuff(Vector3(-36,-25,62),Vector3(-.61,-.47,.64).normalized())


func cuff(anchor: Vector3,direction: Vector3) -> void:
	var rings: Array = []
	for section: Array in [[-16,34],[-12,39],[-9,41],[-6,40],[6,40],
			[11,42],[15,39],[18,38],[24,38]]:
		var p := anchor+direction*float(section[0])
		rings.append([p.x,p.y,p.z,section[1],section[1]])
	loft(rings,GRAIN)
	for step: int in 2:
		var p := anchor+direction*(-9.+19.*step)
		var q := p+direction*1.5
		loft([[p.x,p.y,p.z,42,42],[q.x,q.y,q.z,42,42]],PIPING)
	var pin := anchor+strap_normal(direction)*39.
	var pin2 := pin+strap_normal(direction)*3.4
	var pin3 := pin+strap_normal(direction)*4.8
	loft([[pin.x,pin.y,pin.z,4,4],[pin2.x,pin2.y,pin2.z,4,4],
		[pin3.x,pin3.y,pin3.z,3,3]],BRASS)
	rings.clear()
	for section: Array in [[13,35],[16,45],[21,47],[24,45],[27,47],
			[32,49],[37,46],[40,44],[46,46],[53,46],[64,44],[76,52],
			[93,59],[116,55],[133,59],[192,67],[265,70],[370,76]]:
		var d := float(section[0])
		var p := anchor+direction*d+Vector3.DOWN*maxf(0.,d-30.)*.39
		rings.append([p.x,p.y,p.z,section[1],section[1]])
	loft(rings,CLOTH)


func strap_normal(direction: Vector3) -> Vector3:
	return Vector3.UP.slide(direction).normalized()


# Transport the short axis through the successive stations to keep the
# elliptical sections from flipping on a tight bend.
func loft(rows: Array,dye: Color,axis := Vector3.RIGHT) -> void:
	var centers := PackedVector3Array()
	for row: Array in rows:
		centers.append(Vector3(row[0],row[1],row[2]))
	for i: int in rows.size():
		var next := mini(i+1,rows.size()-1)
		var prev := maxi(i-1,0)
		var tangent := (centers[next]-centers[prev]).normalized()
		axis = axis.slide(tangent).normalized()
		if axis.length_squared()<.5:
			axis = tangent.cross(Vector3.BACK).normalized()
		var across := tangent.cross(axis)
		var base := points.size()
		var radii := Vector2(rows[i][3],rows[i][4])
		var rise := (float(rows[next][3])-float(rows[prev][3]))/maxf(
			1.,centers[next].distance_to(centers[prev]))
		for j: int in SIDES:
			var t := TAU*j/SIDES
			var u := axis*cos(t)
			var v := across*sin(t)
			points.append((centers[i]+u*radii.x+v*radii.y)*.001)
			normals.append((u/radii.x+v/radii.y-tangent*rise/radii.x).normalized())
			colors.append(dye.lightened(.043+.032*sin(i*11.7+j*.89)).srgb_to_linear())
			if i:
				var a := base+j
				var b := base+(j+1)%SIDES
				indices.append_array(PackedInt32Array([a-SIDES,a,b-SIDES,b-SIDES,a,b]))
	# Finish the end faces, including the visible domes of the rivets.
	var start := points.size()-rows.size()*SIDES
	var end := points.size()-SIDES
	for j: int in range(1,SIDES-1):
		indices.append_array(PackedInt32Array([start,start+j,start+j+1,end,end+j+1,end+j]))
