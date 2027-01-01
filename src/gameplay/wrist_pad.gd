class_name WristPad
extends Node3D

# The Field Pad worn on the left forearm. Raising the arm shows the live page on its tube.
# Presentation only: field_pad.gd keeps the state, and the flat page stays as the fallback.
const ASSET := "res://archive/viewmodel/wrist_unit.gltf"
const Prefs = preload("res://first_watch/ui/preferences.gd")
const PAGE := Vector2(696,477)
const GLASS := Vector2(.1,.0685)
const CENTRE := Vector2(.012,.007)
# Along the forearm bone, then out from it.
const SEAT := Vector3(-.225,0,-.043)
const RAISED := Vector3(-.0015,.0045,-.146)
const LOW := Vector3(-.13,-.30,-.19)
const RISE := .48
const FALL := .30
var game
var hands: HeldHands
var unit: Node3D
var glass: MeshInstance3D
var tube: SubViewport
var page: Page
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
var enlarged := false
var mounted := false

# The same page renderer, sized for the tube.
class Page extends PadScreen:
	func _process(delta: float) -> void:
		if game.wrist.visible and game.pad.tab>=0 and wrist_layout.needs_redraw(self,delta):
			kind = "pad"
			queue_redraw()


func setup(session) -> void:
	game = session
	name = "WristPad"
	hide()
	unit = fit()
	if not unit:
		return
	if not find_controls():
		unit.free()
		unit = null
		return
	hands = HeldHands.new()
	add_child(hands)
	if not hands.mount() or not hands.rig or hands.rig.find_bone("lowerarm_l")<0 or hands.rig.find_bone("hand_l")<0:
		unit.free()
		unit = null
		hands.free()
		hands = null
		return
	sound = PadSound.new()
	sound.bus = "SFX"
	add_child(sound)
	for part in hands.rig.get_children():
		if part.name==&"Shell_r" or (part is BoneAttachment3D and part.bone_name.ends_with("_r")):
			part.hide()
	hands.wear(unit)
	build_tube()
	Viewmodel.dress(self)
	for i in 4:
		bulbs.append(unit.find_child("Lamp%d" % i,true,false).get_active_material(0))
	light(Vector3(-.28,.34,.16),Color("ffe6c6"),1.5,1.2)
	light(Vector3(.4,.05,-.1),Color("b9cfe0"),.5,1.2)
	glow = light(Vector3(0,0,-.085),HudArt.INK,0,.16)
	glow.light_specular = 0
	process_mode = Node.PROCESS_MODE_ALWAYS # Finish lowering behind the paused TX-77 record.
	mounted = true


# Do not take over from the flat page with a partial imported model.
func find_controls() -> bool:
	glass = unit.find_child("Screen",true,false) as MeshInstance3D
	needle = unit.find_child("Needle",true,false) as Node3D
	knob = unit.find_child("Knob",true,false) as Node3D
	wheel = unit.find_child("Wheel",true,false) as Node3D
	if not glass or not glass.mesh or not glass.mesh.get_surface_count() or not needle or not knob or not wheel:
		return false
	for i in 4:
		var lamp := unit.find_child("Lamp%d" % i,true,false) as MeshInstance3D
		if not lamp or not lamp.mesh or not lamp.mesh.get_surface_count() or not lamp.get_active_material(0) is BaseMaterial3D:
			return false
	return true


static func fit() -> Node3D:
	if not ResourceLoader.exists(ASSET,"PackedScene"):
		return null
	var scene := load(ASSET) as PackedScene
	var instance := scene.instantiate() if scene and scene.can_instantiate() else null
	if instance and not instance is Node3D:
		instance.free()
		return null
	return instance as Node3D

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
	page = Page.new()
	page.game = game
	page.base = 24
	page.dim = .7
	page.size = PAGE
	tube.add_child(page)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	tube.add_child(copy)
	var face := ColorRect.new()
	face.size = PAGE
	crt.shader = preload("res://gameplay/crt.gdshader")
	face.material = crt
	tube.add_child(face)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("0a0705")
	paint.roughness = .3
	paint.metallic_specular = .22
	paint.emission_enabled = true
	paint.emission = Color.BLACK
	paint.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
	paint.emission_texture = tube.get_texture()
	paint.emission_energy_multiplier = 1.3
	glass.set_surface_override_material(0,paint)


func high_contrast() -> bool:
	return game.watch!=null and Prefs.options.contrast>0


func still() -> bool:
	return GameSettings.value("motion")==0 or (game.watch!=null and Prefs.options.motion>0)


# Canvas stretch can report a full-size page inside a phone-sized window.
static func fits(frame: Vector2) -> bool:
	return frame.x>760 and frame.y>=600 and frame.x/frame.y>1.25


func ready_to_show() -> bool:
	if not mounted or not is_inside_tree() or high_contrast():
		return false
	var viewport := get_viewport()
	return fits((viewport.get_screen_transform()*viewport.get_visible_rect()).size)


func up() -> bool:
	return game.pad.tab>=0 and not enlarged and ready_to_show()


func switch_sound(id: String) -> void:
	if game.watch and not Prefs.options.cues:
		return
	sound.cue(id)
	if game.watch and Prefs.options.cues==1:
		sound.volume_db -= 6


func advance_lift(raised: bool, delta: float) -> void:
	var target := 1.0 if raised else 0.0
	# Reverse in place if the player closes or reopens during the gesture.
	if still():
		lift = target
		power = target
		clock = 0
		sway = Vector2.ZERO
		jolt = 0
		return
	lift = move_toward(lift,target,delta/(RISE if raised else FALL))
	power = move_toward(power,1.0 if raised and lift>.4 else 0.0,delta*(4.6 if raised else 7.0))
	if lift>0:
		clock += delta


func _process(delta: float) -> void:
	if not mounted or (get_tree().paused and not was_up and lift<=0):
		return
	var raised := up()
	advance_lift(raised,delta)
	visible = lift>0
	if raised!=was_up:
		was_up = raised
		seen = Vector2i(-1,-1)
		jolt = 0
		switch_sound("raise" if raised else "lower")
	tube.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
	if not visible:
		seen = Vector2i(-1,-1)
		power = 0
		last_look = game.player.camera.global_basis
		return
	var now := Vector2i(game.pad.tab,game.pad.cursor)
	if raised and now!=seen:
		if seen.x>=0:
			if not still():
				jolt = .32 if now.x!=seen.x else .10
			switch_sound("tab" if now.x!=seen.x else "row")
		seen = now
	jolt *= exp(-13*delta)
	crt.set_shader_parameter("power",power)
	crt.set_shader_parameter("jolt",jolt)
	crt.set_shader_parameter("clock",clock)
	move_arm(delta)
	move_controls(delta)


func move_arm(delta: float) -> void:
	var look: Basis = game.player.camera.global_basis
	var moved := (last_look.inverse()*look).get_euler()
	last_look = look
	if not still():
		sway = (sway+Vector2(moved.y,moved.x)*.3).limit_length(.03)*exp(-9*delta)
	# The elbow leads, the wrist rolls the tube to face the eye, then it settles.
	var climb := 1-pow(1-smoothstep(0,1,lift),2)
	var roll := smoothstep(.12,.86,lift)
	var settle := sin(clampf((lift-.62)/.38,0,1)*PI)*.0045
	var at := LOW.lerp(RAISED,climb)+Vector3(0,settle,0)
	at.x += sin(climb*PI)*-.03
	at += Vector3(sin(clock*.8)*.0006-sway.x*.12,sin(clock*1.55)*.0009+sway.y*.1,0)
	var fore := Vector3(.86,.42,-.5).lerp(Vector3(1,.012,-.02),roll)
	var back := Vector3(-.25,.95,.35).lerp(Vector3(.02,.035,1),roll)
	hands.present(at,fore,back,Vector3(1,.02,-.16))


func move_controls(delta: float) -> void:
	var health: float = float(game.hp)/game.progress.max_hp()
	var flutter := sin(clock*23)*.004+sin(clock*7.3)*.006
	needle.rotation.y = deg_to_rad(lerpf(222,-42,health*power))+flutter
	if still():
		turns = Vector2(seen)
	else:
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
	if lift<.9 or not is_instance_valid(glass):
		return Vector2.INF
	var frame := get_viewport().get_visible_rect().size
	var reach := tan(deg_to_rad(Viewmodel.LENS*.5))
	var ray := Vector3((point.x/frame.x*2-1)*reach*frame.x/frame.y,(1-point.y/frame.y*2)*reach,-1)
	var eye: Transform3D = game.player.camera.global_transform
	var home := glass.global_transform.affine_inverse()
	var start := home*eye.origin
	var way := home.basis*(eye.basis*ray)
	if is_zero_approx(way.y):
		return Vector2.INF
	var distance := (.0135-start.y)/way.y
	if distance<=0:
		return Vector2.INF
	var hit := start+way*distance
	var at := Vector2((hit.x-CENTRE.x)/GLASS.x,(hit.z+CENTRE.y)/GLASS.y)
	at *= 1+at.length_squared()*.09
	return (at+Vector2(.5,.5))*PAGE
