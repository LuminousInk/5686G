class_name FirstFrames
extends RefCounted
# The first time a lamp, a shot or the yard map is drawn, the renderer stops to build what it needs.
# Draw each of them once into a small hidden view while the loading page is still up.
# Nothing here belongs to the game: the view, its lens and its lamps are all thrown away again.
const SIZE := Vector2i(320,180)
const TURNS := 4
static var done := false


static func wanted() -> bool:
	return not done and DisplayServer.get_name()!="headless"


# `say` puts a line on the loading page. Returns how many frames were drawn.
static func warm(game, say := Callable()) -> int:
	done = true
	var rig = game.get_parent().lighting
	var screen: Viewport = game.get_viewport()
	var view := SubViewport.new()
	view.size = SIZE
	# What gets built depends on how the real screen is drawn, so copy that.
	for key in ["msaa_3d","screen_space_aa","use_taa","use_debanding","use_hdr_2d","positional_shadow_atlas_size","positional_shadow_atlas_16_bits","mesh_lod_threshold"]:
		view.set(key,screen.get(key))
	for i in 4:
		view.set_positional_shadow_atlas_quadrant_subdiv(i,screen.get_positional_shadow_atlas_quadrant_subdiv(i))
	view.process_mode = Node.PROCESS_MODE_ALWAYS
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var eye := Camera3D.new()
	var own: Camera3D = game.player.camera
	eye.fov = own.fov
	eye.near = own.near
	eye.far = own.far
	eye.cull_mask = own.cull_mask
	eye.attributes = own.attributes
	view.add_child(eye)
	game.add_child(view)
	eye.global_transform = own.global_transform
	eye.make_current()
	if say.is_valid():
		say.call("Lighting the yard")
	var drawn := await look(eye)
	# A lamp in the hand throws shadows and the truck's does not. Each is built separately.
	for shadows in [true,false]:
		var lamp := SpotLight3D.new()
		lamp.shadow_enabled = shadows
		lamp.spot_range = 45
		lamp.spot_angle = 50
		lamp.light_energy = 4
		eye.add_child(lamp)
		drawn += await look(eye)
		lamp.free()
	drawn += await shot(game.armory.vfx,eye)
	# The yard map looks straight down on everything at once.
	var chart: Camera3D = game.overview.camera
	eye.projection = chart.projection
	eye.size = maxf(82,chart.size)
	eye.near = chart.near
	eye.far = chart.far
	eye.environment = game.overview.clear_air()
	eye.global_transform = chart.global_transform
	await frame(eye)
	view.queue_free()
	return drawn+1


static func frame(node: Node) -> void:
	await node.get_tree().process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw


static func look(eye: Camera3D) -> int:
	for i in TURNS:
		eye.rotation.y += TAU/TURNS
		await frame(eye)
	return TURNS


# Every picture a shot can leave, without a shot: no round, no sound and no hit.
static func shot(vfx: WeaponVfxPool, eye: Camera3D) -> int:
	var mode := vfx.process_mode
	vfx.process_mode = Node.PROCESS_MODE_ALWAYS
	var ahead := eye.global_position-eye.global_basis.z*2.5
	var back := eye.global_basis.z
	vfx.muzzle(eye,ahead,Color("ffb364"))
	for kind in ["metal","stone"]:
		vfx.burst(kind,ahead,back)
	vfx.hole("stone",ahead,back)
	vfx.eject(ahead,Vector3.ZERO,-500)
	var round: MeshInstance3D = vfx.rounds[0].node
	round.global_position = ahead
	round.show()
	for i in 3:
		await frame(eye)
	vfx.clear()
	vfx.follow = null
	vfx.process_mode = mode
	return 3
