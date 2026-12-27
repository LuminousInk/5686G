class_name HeldHands
extends Node3D

# Cosmetic Handcraft rig posed around the held weapon. It never feeds gameplay.
const ASSET := "res://archive/viewmodel/handcraft_preview.glb"
const PALETTE := {
	"Lining":Color("1d1712"),"Crease":Color("15100c"),"Porcelain":Color("4a4a33"),"Frost":Color("5a4632"),
	"Sole":Color("33261b"),"Titanium":Color("5b5a55"),"Signal":Color("8a5a26"),"Bronze":Color("6b5230")
}
const FINGERS := ["index","middle","ring","pinky"]
# Wrist position, hand forward, hand back, forearm forward. Weapon space, metres.
const GRIP := [Vector3(.047,.024,.094),Vector3(-.06,-.38,-.92),Vector3(1,-.02,-.08),Vector3(-.3,.3,-.9)]
const GUARD := [Vector3(-.075,-.012,-.285),Vector3(.62,.06,-.78),Vector3(-.28,-.95,-.12),Vector3(.38,.42,-.82)]
const CELL := [Vector3(-.13,.06,-.02),Vector3(.5,.45,-.74),Vector3(-.85,.4,-.3),Vector3(.34,.84,-.42)]
var rig: Skeleton3D


func mount() -> bool:
	if not ResourceLoader.exists(ASSET,"PackedScene"):
		return false
	var scene := (load(ASSET) as PackedScene).instantiate() as Node3D
	rig = scene.find_children("*","Skeleton3D",true,false)[0]
	for mesh: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		mesh.extra_cull_margin = 2
		for i in mesh.mesh.get_surface_count():
			var paint: StandardMaterial3D = mesh.mesh.surface_get_material(i).duplicate()
			paint.albedo_color = PALETTE.get(paint.resource_name,Color("4a4a33"))
			paint.roughness = maxf(paint.roughness,.62)
			if paint.resource_name in ["Porcelain","Frost","Sole"]:
				worn(paint,Vector3(5,5,5))
			mesh.set_surface_override_material(i,paint)
	add_child(scene)
	for side in ["l","r"]:
		# The right elbow stays behind the stock; a long sleeve there would swing back into view.
		sleeve("lowerarm_"+side,.5 if side=="l" else .2)
	curl("r",[.42,.55,.3],[1.05,1.35,.8],Vector3(.5,.2,-.35))
	pose("r",GRIP)
	support(0)
	return true


# Swing the left hand from the handguard to the fusion cell.
func support(reach: float, travel := Vector3.ZERO) -> void:
	var mix := []
	for i in 4:
		mix.append(GUARD[i].lerp(CELL[i],reach))
	mix[0] += travel
	pose("l",mix)
	var grip := lerpf(1,.62,reach)
	curl("l",[.7*grip,.95*grip,.5*grip],[.78*grip,1.0*grip,.55*grip],Vector3(-.15,.1,-.42))


func pose(side: String, at: Array) -> void:
	# The left skeleton rests half a turn about its fingers, so its palm axis is flipped.
	var back: Vector3 = at[2]*(-1 if side=="l" else 1)
	var arm := facing(at[3],back)
	var hand := facing(at[1],back)
	var bone := rig.find_bone("lowerarm_"+side)
	rig.set_bone_pose_position(bone,at[0])
	rig.set_bone_pose_rotation(bone,arm.get_rotation_quaternion())
	rig.set_bone_pose_rotation(rig.find_bone("hand_"+side),(arm.inverse()*hand).get_rotation_quaternion())


func curl(side: String, index: Array, others: Array, thumb: Vector3) -> void:
	var flip := -1.0 if side=="l" else 1.0
	for finger in FINGERS:
		for joint in 3:
			var angle: float = (index if finger=="index" else others)[joint]
			turn("%s_0%d_%s" % [finger,joint+1,side],Quaternion(Vector3.UP,angle*flip))
	for joint in 3:
		turn("thumb_0%d_%s" % [joint+1,side],Quaternion.from_euler(thumb*Vector3(flip,flip,1)*(1.0 if joint==0 else .6)))


# Buckle the wrist unit over the left sleeve.
func wear(unit: Node3D) -> void:
	var anchor := BoneAttachment3D.new()
	rig.add_child(anchor)
	anchor.bone_name = "lowerarm_l"
	unit.transform = Transform3D(Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP),WristPad.SEAT)
	anchor.add_child(unit)


# Hold the unit so its glass centre sits at a point, with a loose resting hand.
func present(at: Vector3, fore: Vector3, back: Vector3, hand: Vector3) -> void:
	var arm := facing(fore,-back)
	var glass := WristPad.SEAT+Vector3(WristPad.CENTRE.x,-WristPad.CENTRE.y,-.0135)
	pose("l",[at-arm*glass,fore.normalized()+hand-Vector3.RIGHT,back,fore])
	curl("l",[.32,.38,.2],[.42,.5,.28],Vector3(-.1,.12,-.2))


func turn(title: String, by: Quaternion) -> void:
	var bone := rig.find_bone(title)
	rig.set_bone_pose_rotation(bone,rig.get_bone_rest(bone).basis.get_rotation_quaternion()*by)


# The rig points its fingers along +X with the back of the hand along +Z.
static func facing(forward: Vector3, back: Vector3) -> Basis:
	var x := forward.normalized()
	var y := back.cross(x).normalized()
	return Basis(x,y,x.cross(y))


# Carry a creased canvas sleeve from the short source cuff past the screen edge.
func sleeve(title: String, reach: float) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in 30:
		var t := ring/29.0
		for side in 25:
			var turn_angle := TAU*side/24.0
			var fold := .0022*sin(ring*1.9+sin(turn_angle*2)*1.6)+.0012*sin(turn_angle*5+ring*.7)
			var wide := lerpf(.041,.062,t)+fold+(.004 if ring<2 else 0.0)
			tool.set_uv(Vector2(side/24.0*2,t*4))
			tool.add_vertex(Vector3(-.105-t*reach,cos(turn_angle)*wide,sin(turn_angle)*wide))
	for ring in 29:
		for side in 24:
			var a := ring*25+side
			for offset in [0,1,25,1,26,25]:
				tool.add_index(a+offset)
	tool.generate_normals()
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color("5d5638")
	cloth.roughness = .95
	cloth.normal_enabled = true
	cloth.normal_texture = weave()
	cloth.uv1_scale = Vector3(3,3,1)
	cloth.albedo_texture = grime()
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var visual := MeshInstance3D.new()
	visual.mesh = tool.commit()
	visual.material_override = cloth
	var anchor := BoneAttachment3D.new()
	rig.add_child(anchor)
	anchor.bone_name = title
	anchor.add_child(visual)


# Scuffs, dust and rubbed high spots, so nothing on the arm reads as one flat colour.
static func worn(paint: StandardMaterial3D, scale_by: Vector3) -> void:
	paint.albedo_texture = grime()
	paint.albedo_color = paint.albedo_color.lightened(.12)
	paint.roughness_texture = grime()
	paint.roughness = 1
	paint.uv1_triplanar = true
	paint.uv1_scale = scale_by
	paint.normal_enabled = true
	paint.normal_texture = pores
	paint.normal_scale = .55


static var dirt: ImageTexture
static var pores: ImageTexture
static var fabric: ImageTexture


static func grime() -> ImageTexture:
	if not dirt:
		var coarse := FastNoiseLite.new()
		coarse.frequency = .012
		coarse.fractal_octaves = 5
		var grain := FastNoiseLite.new()
		grain.noise_type = FastNoiseLite.TYPE_CELLULAR
		grain.frequency = .11
		var a := coarse.get_seamless_image(256,256)
		var b := grain.get_seamless_image(256,256)
		var mix := Image.create(256,256,false,Image.FORMAT_RGB8)
		for y in 256:
			for x in 256:
				var broad := smoothstep(.28,.72,a.get_pixel(x,y).r)
				var fine := b.get_pixel(x,y).r
				var tone := lerpf(.52,1,broad)*lerpf(.82,1,fine)
				mix.set_pixel(x,y,Color(tone,tone*lerpf(.9,1,broad),tone*lerpf(.74,.98,broad)))
		mix.generate_mipmaps()
		dirt = ImageTexture.create_from_image(mix)
		b.convert(Image.FORMAT_L8)
		b.bump_map_to_normal_map(1.6)
		b.generate_mipmaps(true)
		pores = ImageTexture.create_from_image(b)
	return dirt


static func weave() -> ImageTexture:
	if not fabric:
		var image := Image.create(128,128,false,Image.FORMAT_L8)
		for y in 128:
			for x in 128:
				var thread := sin(x*TAU/8) if (x/8+y/8)%2==0 else sin(y*TAU/8)
				image.set_pixel(x,y,Color.from_hsv(0,0,.5+thread*.3))
		image.bump_map_to_normal_map(2)
		image.generate_mipmaps(true)
		fabric = ImageTexture.create_from_image(image)
	return fabric
