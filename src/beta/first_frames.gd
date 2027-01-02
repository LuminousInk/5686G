class_name FirstFrames
extends RefCounted
# The first time a lamp, a shot or the yard map is drawn, the renderer stops to build what it needs.
# Draw each of them once while the loading page is still up, behind a plain sheet under that page.
# What gets built depends on how the real screen is drawn, so this uses the real screen.
const SHEET := 109
static var done := false


static func wanted() -> bool:
	return not done and DisplayServer.get_name()!="headless"


# `say` puts a line on the loading page. Returns how many frames were drawn.
static func warm(game, say := Callable()) -> int:
	done = true
	var screen: Viewport = game.get_viewport()
	var before := screen.get_camera_3d()
	var hidden := screen.disable_3d
	var sheet := CanvasLayer.new()
	sheet.layer = SHEET
	sheet.process_mode = Node.PROCESS_MODE_ALWAYS
	var cover := ColorRect.new()
	cover.color = Color(RenderingServer.get_default_clear_color(),1)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.add_child(cover)
	game.add_child(sheet)
	if say.is_valid():
		say.call("Lighting the yard")
	# The sheet has to be up before anything shows behind it.
	await frame(game)
	var own: Camera3D = game.player.camera
	var eye := Camera3D.new()
	eye.fov = own.fov
	eye.near = own.near
	eye.far = own.far
	eye.cull_mask = own.cull_mask
	eye.attributes = own.attributes
	game.add_child(eye)
	eye.global_transform = own.global_transform
	eye.make_current()
	screen.disable_3d = false
	# A lamp in the hand throws shadows and the truck's does not. Each is built separately.
	var lamp := SpotLight3D.new()
	lamp.shadow_enabled = true
	lamp.spot_range = 45
	lamp.spot_angle = 50
	lamp.light_energy = 4
	eye.add_child(lamp)
	await frame(eye)
	lamp.hide()
	await shot(game.armory.vfx,eye)
	# The yard map looks down on everything at once, so a lamp there reaches everything at once.
	var chart: Camera3D = game.overview.camera
	eye.projection = chart.projection
	eye.size = maxf(82,chart.size)
	eye.near = chart.near
	eye.far = chart.far
	eye.environment = game.overview.clear_air()
	eye.global_transform = chart.global_transform
	lamp.spot_range = 200
	lamp.show()
	await frame(eye)
	lamp.shadow_enabled = false
	await frame(eye)
	screen.disable_3d = hidden
	eye.queue_free()
	if is_instance_valid(before):
		before.make_current()
	sheet.queue_free()
	return 7


static func frame(node: Node) -> void:
	await node.get_tree().process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw


# Every picture a shot can leave, without a shot: no round, no sound and no hit.
static func shot(vfx: WeaponVfxPool, eye: Camera3D) -> void:
	var mode := vfx.process_mode
	vfx.process_mode = Node.PROCESS_MODE_ALWAYS
	var ahead := eye.global_position-eye.global_basis.z*2.5
	var back := eye.global_basis.z
	vfx.muzzle(eye,ahead,Color("ffb364"))
	for kind in ["metal","stone"]:
		vfx.burst(kind,ahead,back)
	vfx.hole("stone",ahead,back)
	vfx.eject(ahead,Vector3.ZERO,-500)
	var tracer: Dictionary = vfx.rounds[0]
	tracer.paint.set_shader_parameter("tail",ahead-eye.global_basis.x)
	tracer.paint.set_shader_parameter("head",ahead+eye.global_basis.x)
	tracer.node.show()
	for i in 3:
		await frame(eye)
	vfx.clear()
	vfx.follow = null
	vfx.process_mode = mode
