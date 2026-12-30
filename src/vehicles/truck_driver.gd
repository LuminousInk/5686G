extends Skeleton3D

# Only glimpsed between steel slats. One skinned draw for the seated
# courier, with two solved arm chains attached to the real steering wheel.
const TORSO := Vector3(.42,1.0,.096)
const DUCK := Color("705635")
const DRAB := Color("4f4832")
const SCARF := Color("974022")
const HIDE := Color("47301e")
const SEAM := Color("a58a58")
const GLASS := Color("183133")
const BRASS := Color("b28048")
const DARK := Color("251b15")
const JOINTS := ["Jacket","Head","LeftSleeve","LeftCuff","LeftGlove","RightSleeve","RightCuff","RightGlove"]
static var coat: ArrayMesh
var posture := Vector3.ZERO
var clock := 0.


func _init() -> void:
	name = "Courier"
	var skin := Skin.new()
	for joint in JOINTS:
		skin.add_bind(add_bone(joint),Transform3D.IDENTITY)
	if not coat:
		coat = tailor()
	var figure := MeshInstance3D.new()
	figure.mesh = coat
	figure.skin = skin
	figure.skeleton = NodePath("..")
	figure.layers |= Visuals.BOUNCED
	figure.custom_aabb = AABB(Vector3(.03,.83,-.13),Vector3(.78,1.1,.96))
	figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(figure)
	hide()


# Each row specifies height, transverse and forward radii, cloth, and
# optionally a forward shift. The mirrored outlines share a single skin.
static func sew(tool: SurfaceTool, joint: int, anchor: Vector3, bands: Array, count := 12) -> void:
	var base := int(tool.get_meta(&"offset",0))
	tool.set_meta(&"offset",base+count*bands.size())
	tool.set_bones(PackedInt32Array([joint,0,0,0]))
	tool.set_weights(PackedFloat32Array([1.,0.,0.,0.]))
	for i in bands.size():
		var band: Array = bands[i]
		var lower: Array = bands[maxi(0,i-1)]
		var upper: Array = bands[mini(i+1,bands.size()-1)]
		var taper: float = (lower[1]-upper[1])/maxf(upper[0]-lower[0],.001)
		var shift: float = band[4] if band.size()>4 else 0.
		var offset: float = band[5] if band.size()>5 else 0.
		for j in count:
			var angle := j*TAU/count-PI*.5
			var x := cos(angle)
			var z := sin(angle)
			tool.set_normal(Vector3(x,taper,z).normalized())
			tool.set_uv(Vector2(float(j)/count*2.,band[0]*4.))
			tool.set_color(Color(band[3]).darkened(.06*sin(i+j*1.2)))
			tool.add_vertex(anchor+Vector3(offset+x*band[1],band[0],shift+z*band[2]))
			if i:
				var a := base+count*i+j
				var b := base+count*i+(j+1)%count
				for index in [a-count,b-count,a,b-count,b,a]:
					tool.add_index(index)


static func tailor() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cloth := StandardMaterial3D.new()
	cloth.roughness = .74
	cloth.vertex_color_use_as_albedo = true
	var weave := Image.create(32,32,false,Image.FORMAT_RGB8)
	for i in 32:
		for j in 32:
			var thread := .925+.032*sin((i-j)*PI*.5)+.041*cos(i*8.991+j*32.012)
			weave.set_pixel(i,j,Color(thread,thread,thread))
	weave.generate_mipmaps()
	cloth.albedo_texture = ImageTexture.create_from_image(weave)
	tool.set_material(cloth)
	sew(tool,0,Vector3.ZERO,[
		[-.11,.17,.14,DRAB],[.04,.178,.133,DRAB],[.067,.178,.14,HIDE],[.095,.181,.14,HIDE],
		[.112,.173,.147,DUCK],[.16,.168,.134,DRAB],[.292,.186,.147,DUCK],[.369,.232,.141,DUCK],
		[.424,.228,.124,DUCK],[.458,.133,.117,SEAM],[.483,.06,.082,DRAB]])
	# Leather shoulder belt and its weathered keeper.
	sew(tool,0,Vector3.ZERO,[
		[.067,.025,.015,HIDE,.117,-.109],[.16,.032,.013,HIDE,.128,-.061],[.211,.032,.015,SEAM,.143,-.019],
		[.218,.032,.015,HIDE,.148,-.014],[.245,.032,.016,HIDE,.15,.01],[.252,.033,.015,BRASS,.15,.014],
		[.29,.032,.012,HIDE,.145,.045],[.371,.031,.013,HIDE,.121,.121],[.436,.032,.018,SEAM,.081,.164]],8)
	sew(tool,0,Vector3(0,0,.024),[[.408,.114,.122,SCARF],[.443,.132,.124,SCARF],[.462,.126,.115,HIDE],[.486,.117,.118,SCARF],[.547,.098,.098,HIDE]])
	# A tie over nose and mouth, goggles and a soft-crowned work cap.
	sew(tool,1,Vector3.ZERO,[
		[-.036,.074,.083,HIDE],[.017,.097,.11,SCARF,.03],[.036,.101,.128,HIDE,.03],
		[.062,.109,.142,SCARF,.03],[.107,.108,.133,SCARF,.022],[.114,.108,.13,DARK,.021],
		[.137,.116,.13,HIDE,.018],[.176,.12,.133,DARK,.016],[.211,.112,.123,DUCK,.014]])
	sew(tool,1,Vector3.ZERO,[
		[.171,.124,.142,HIDE,.02],[.177,.146,.198,DARK,.055],[.185,.147,.201,SEAM,.055],
		[.19,.139,.193,DUCK,.052],[.194,.119,.136,HIDE],[.216,.127,.147,DRAB],
		[.251,.121,.136,DUCK],[.285,.068,.086,DUCK],[.293,.001,.001,SEAM]],16)
	sew(tool,1,Vector3.ZERO,[
		[.122,.115,.139,HIDE,.019],[.128,.119,.142,SEAM,.02],[.154,.12,.14,HIDE,.02],[.159,.118,.134,DARK,.018]])
	for side in [1.,-1.]:
		sew(tool,1,Vector3(.052*side,.14,.142),[
			[-.036,.025,.021,DARK],[-.023,.049,.03,BRASS],[.019,.049,.03,BRASS],[.036,.018,.017,HIDE]],10)
		sew(tool,1,Vector3(.052*side,.14,.159),[
			[-.027,.02,.017,DARK],[-.017,.041,.021,GLASS],[.016,.041,.021,GLASS],[.024,.026,.018,SEAM]],10)
		sew(tool,1,Vector3(.052*side-.018,.149,.178),
			[[-.002,.013,.002,GLASS],[.001,.015,.003,Color("80979a")],[.005,.003,.003,GLASS]],8)
	for joint in [2,5]:
		sew(tool,joint,Vector3.ZERO,[
			[-.045,.042,.042,DRAB],[.003,.082,.086,DUCK],[.05,.081,.084,DUCK],[.065,.072,.076,DRAB],
			[.08,.08,.079,DUCK],[.202,.069,.068,DRAB],[.235,.068,.071,DUCK],[.258,.073,.071,DRAB],
			[.281,.06,.062,DUCK],[.323,.063,.064,DRAB],[.358,.049,.049,DRAB]],10)
		sew(tool,joint+1,Vector3.ZERO,[
			[-.038,.045,.046,DRAB],[.01,.069,.072,DUCK],[.061,.07,.063,DRAB],[.094,.063,.061,DUCK],
			[.195,.055,.057,DUCK],[.21,.06,.059,HIDE],[.226,.058,.058,SEAM],[.24,.053,.053,HIDE],
			[.28,.043,.044,HIDE],[.326,.034,.037,DARK]],10)
		sew(tool,joint+2,Vector3.ZERO,[
			[-.064,.035,.036,HIDE],[-.038,.053,.043,DRAB],[.026,.052,.042,HIDE],
			[.046,.048,.046,HIDE],[.061,.035,.038,DARK],[.063,.002,.002,HIDE]],10)
		for knuckle in 4:
			sew(tool,joint+2,Vector3(0,.035-.024*knuckle,.027),[
				[-.013,.034,.016,DARK],[-.006,.047,.02,HIDE],[.009,.042,.019,DUCK],[.012,.036,.015,DARK]],8)
		sew(tool,joint+2,Vector3(-.037 if joint==2 else .037,.008,-.016),[
			[-.041,.016,.018,DARK],[-.02,.022,.025,HIDE],[.02,.017,.021,DUCK],[.038,.012,.015,HIDE]],8)
	return tool.commit()


func limb(joint: int, start: Vector3, end: Vector3) -> void:
	var along := end-start
	var frame := Basis(Quaternion(Vector3.UP,along.normalized()))
	frame.y = along/.32
	set_bone_pose(joint,Transform3D(frame,start))


func grip(joint: int, shoulder: Vector3, hold: Vector3, side: float) -> void:
	var axis := shoulder.direction_to(hold)
	var reach := shoulder.distance_to(hold)*.5
	var out := Vector3(side*.51,-1,0).slide(axis).normalized()
	var elbow := shoulder+axis*reach+out*sqrt(maxf(.003,.335*.335-reach*reach))
	limb(joint,shoulder,elbow)
	limb(joint+1,elbow,hold)
	set_bone_pose(joint+2,Transform3D(Basis(Vector3.FORWARD,-.26*side),hold))


func tick(body, delta: float) -> void:
	var car = body.car
	var seated: bool = car.driving and body.phase>.16
	if visible!=seated:
		visible = seated
	if not visible:
		posture = Vector3.ZERO
		return
	clock += delta
	var bump: float = clampf(car.wheels[0].speed_up+car.wheels[1].speed_up,-2,2)
	var reaction := Vector3(bump*.034,clampf(car.guns.yaw,-.78,.78),clampf(car.steer,-.46,.46)*.22)
	posture = posture.lerp(reaction,1.-exp(-10*delta))
	var settle := 1.-smoothstep(.16,.77,body.phase)
	var step_in := Vector3(.075,-.094,-.024)*settle
	var chest := Basis.from_euler(Vector3(posture.x+.12*settle,posture.y*.28,posture.z-.15*settle))
	var base := TORSO+step_in+Vector3.UP*(sin(clock*1.8)*.004-posture.x*.16)
	set_bone_pose(0,Transform3D(chest,base))
	set_bone_pose(1,Transform3D(Basis.from_euler(posture),base+chest*Vector3(0,.484,.011)))
	var turn := clampf(car.steer*5,-.67,.67)
	for side: float in [1.,-1.]:
		var angle := 1.29*side+turn
		var hold: Vector3 = body.helm.position+body.helm_rest*Vector3(sin(angle)*.19,cos(angle)*.19,-.012)
		grip(2 if side>0 else 5,base+chest*Vector3(.187*side,.406,.02),hold,side)
