class_name WristPad
extends Node3D

# The Field Pad worn on the left forearm. Raising the arm shows the live page on its tube.
# Presentation only: field_pad.gd keeps the state, and the flat page stays as the fallback.
const ASSET := "res://archive/viewmodel/wrist_unit.gltf"
const PAGE := Vector2(696,477)
const GLASS := Vector2(.1,.0685)
const CENTRE := Vector2(.012,.007)
# The CRT surface is a shallow paraboloid, 2.4 mm proud at its centre.
const CROWN := .0142
const SAG := Vector2(.005952,.003648)
# Along the forearm bone, then out from it.
const SEAT := Vector3(-.225,0,-.043)
const RAISED := Vector3(-.0015,.0045,-.146)
const LOW := Vector3(-.13,-.30,-.19)
const RISE := .62
const FALL := .36
var game
var hands: HeldHands
var unit: Node3D
var glass: MeshInstance3D
var tube: SubViewport
var page
var phosphor: MeshInstance2D
var crt := ShaderMaterial.new()
var glow: OmniLight3D
var needle: Node3D
var knob: Node3D
var wheel: Node3D
var bulbs := []
var lift := 0.0
var power := 0.0
var jolt := 0.0
var clock := 0.0
var sway := Vector2.ZERO
var last_look := Basis.IDENTITY
var seen := Vector2i(-1,-1)
var turns := Vector2.ZERO
var sound: PadSound
var was_up := false


func setup(session) -> void:
	game = session
	name = "WristPad"
	hide()
	unit = fit()
	if not unit:
		return
	hands = HeldHands.new()
	add_child(hands)
	if not hands.mount():
		unit.free()
		unit = null
		return
	sound = PadSound.new()
	add_child(sound)
	for part in hands.rig.get_children():
		if part.name==&"Shell_r" or (part is BoneAttachment3D and part.bone_name.ends_with("_r")):
			part.hide()
	hands.wear(unit)
	glass = unit.find_child("Screen",true,false)
	needle = unit.find_child("Needle",true,false)
	knob = unit.find_child("Knob",true,false)
	wheel = unit.find_child("Wheel",true,false)
	build_tube()
	Viewmodel.dress(self)
	for i in 4:
		bulbs.append(unit.find_child("Lamp%d" % i,true,false).get_active_material(0))
	light(Vector3(-.28,.34,.16),Color("ffe6c6"),1.5,1.2)
	light(Vector3(.4,.05,-.1),Color("b9cfe0"),.5,1.2)
	glow = light(Vector3(0,0,-.085),HudArt.INK,0,.16)
	glow.light_specular = 0


static func fit() -> Node3D:
	var path := Visuals.source(ASSET)
	if path.is_empty():
		return null
	return (load(path) as PackedScene).instantiate()


func light(at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.light_cull_mask = Viewmodel.LAYER
	lamp.light_bake_mode = Light3D.BAKE_DISABLED
	add_child(lamp)
	lamp.light_specular = .16
	return lamp


func build_tube() -> void:
	tube = SubViewport.new()
	tube.size = Vector2i(PAGE*2)
	tube.size_2d_override = Vector2i(PAGE)
	tube.size_2d_override_stretch = true
	tube.disable_3d = true
	tube.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(tube)
	page = preload("res://gameplay/wrist_page.gd").new()
	page.game = game
	page.size = PAGE
	tube.add_child(page)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The live page follows the actual curved screen in the native canvas.
	# It shares the glass UVs and forearm pose, independent of TAA and FSR.
	crt.shader = preload("res://gameplay/crt.gdshader")
	crt.set_shader_parameter("glass",GLASS)
	crt.set_shader_parameter("centre",CENTRE)
	crt.set_shader_parameter("sag",SAG)
	crt.set_shader_parameter("crown",CROWN)
	phosphor = MeshInstance2D.new()
	phosphor.mesh = glass.mesh
	phosphor.material = crt
	phosphor.texture = tube.get_texture()
	phosphor.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	phosphor.hide()
	add_child(phosphor)
	RenderingServer.frame_pre_draw.connect(project)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("090704")
	paint.roughness = .28
	paint.metallic_specular = .21
	glass.set_surface_override_material(0,paint)


# Portrait and narrow windows keep the readable flat page.
func ready_to_show() -> bool:
	if not unit or not is_inside_tree():
		return false
	var frame := get_viewport().get_visible_rect().size
	var pixels := get_viewport().get_screen_transform().x.length()
	return frame.x*pixels>760 and frame.y>0 and frame.x/frame.y>1.25


func up() -> bool:
	return game.pad.tab>=0 and ready_to_show()


func _process(delta: float) -> void:
	if not unit:
		return
	var raised := up()
	lift = move_toward(lift,1.0 if raised else 0.0,delta/(RISE if raised else FALL))
	visible = lift>0
	if raised!=was_up:
		was_up = raised
		sound.cue("raise" if raised else "lower")
	tube.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
	if not visible:
		phosphor.hide()
		seen = Vector2i(-1,-1)
		power = 0
		page.stamp.clear()
		last_look = game.player.camera.global_basis
		return
	clock += delta
	power = move_toward(power,1.0 if raised and lift>.5 else 0.0,delta*(3.2 if raised else 7.0))
	var now := Vector2i(game.pad.tab,game.pad.cursor)
	if raised and now!=seen:
		if seen.x>=0:
			jolt = 1.0 if now.x!=seen.x else .22
			sound.cue("tab" if now.x!=seen.x else "row")
		seen = now
	jolt *= exp(-13*delta)
	crt.set_shader_parameter("power",power)
	crt.set_shader_parameter("jolt",jolt)
	crt.set_shader_parameter("clock",clock)
	move_arm(delta)
	move_controls(delta)


# BoneAttachment3D updates after the arm pose. Read that same frame's
# transformation immediately before drawing, including a rapid turn.
func project() -> void:
	phosphor.visible = power>0 and is_visible_in_tree() and not get_viewport().disable_3d
	if not phosphor.visible:
		return
	var frame := get_viewport().get_visible_rect().size
	var lens: Transform3D = game.player.camera.global_transform.affine_inverse()*glass.global_transform
	phosphor.position = frame*.5
	crt.set_shader_parameter("lens",lens)
	crt.set_shader_parameter("focal",frame.y*.5/tan(deg_to_rad(Viewmodel.LENS*.5)))


func move_arm(delta: float) -> void:
	var look: Basis = game.player.camera.global_basis
	var moved := (last_look.inverse()*look).get_euler()
	last_look = look
	sway = (sway+Vector2(moved.y,moved.x)*.3).limit_length(.03)*exp(-9*delta)
	# The elbow leads, the wrist rolls the tube to face the eye, then it settles.
	var climb := 1-pow(1-lift,3.2)
	var roll := smoothstep(.12,.86,lift)
	var settle := sin(clampf((lift-.62)/.38,0,1)*PI)*.0045
	var at := LOW.lerp(RAISED,climb)+Vector3(0,settle,0)
	at.x += sin(climb*PI)*-.03
	at += Vector3(sin(clock*.8)*.0006-sway.x*.12,sin(clock*1.55)*.0009+sway.y*.1,0)
	var fore := Vector3(.86,.42,-.5).lerp(Vector3(1,.012,-.02),roll)
	var back := Vector3(-.25,.95,.35).lerp(Vector3(.02,.035,1),roll)
	hands.present(at,fore,back,Vector3(1,.02,-.16))
	# Input may arrive before the deferred BoneAttachment3D update.
	# Synchronize just the buckle so the ray sees this frame's pose.
	var buckle := unit.get_parent() as BoneAttachment3D
	buckle.transform = hands.rig.get_bone_global_pose(buckle.bone_idx)


func move_controls(delta: float) -> void:
	var health: float = float(game.hp)/game.progress.max_hp()
	var flutter := sin(clock*23)*.004+sin(clock*7.3)*.006
	needle.rotation.y = deg_to_rad(lerpf(222,-42,health*power))+flutter
	turns.x = Viewmodel.ease_to(turns.x,maxf(0,seen.x),22,delta)
	turns.y = Viewmodel.ease_to(turns.y,maxf(0,seen.y),20,delta)
	knob.rotation.y = deg_to_rad(150-turns.x*40)
	wheel.rotation.x = turns.y*.42
	for i in 4:
		var hot: float = power if i==game.pad.tab else 0.0
		bulbs[i].emission_enabled = true
		bulbs[i].emission = Color("ff3000")
		bulbs[i].emission_energy_multiplier = Viewmodel.ease_to(bulbs[i].emission_energy_multiplier,.02+hot*.55,24,delta)
		bulbs[i].albedo_color = Color("4a1d05")
	glow.light_energy = power*(.05+jolt*.02)


# Follow a window point through the held lens to the page behind the curved glass.
func touch(point: Vector2) -> Vector2:
	var frame := get_viewport().get_visible_rect().size
	var reach := tan(deg_to_rad(Viewmodel.LENS*.5))
	var ray := Vector3((point.x/frame.x*2-1)*reach*frame.x/frame.y,(1-point.y/frame.y*2)*reach,-1)
	var eye: Transform3D = game.player.camera.global_transform
	var home := glass.global_transform.affine_inverse()
	var start := home*eye.origin
	var way := home.basis*(eye.basis*ray)
	if absf(way.y)<.00001:
		return Vector2(-1,-1)
	var depth := CROWN
	var at := Vector2.ZERO
	for i in 3:
		var hit := start+way*((depth-start.y)/way.y)
		at = Vector2((hit.x-CENTRE.x)/GLASS.x,(hit.z+CENTRE.y)/GLASS.y)
		depth = CROWN-(at*at).dot(SAG)
	at *= 1+at.length_squared()*.09
	return (at+Vector2(.5,.5))*PAGE
