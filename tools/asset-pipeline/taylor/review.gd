extends RefCounted

# Optional native views for the authorized project only. Eye and aim are
# Wattz-local coordinates with heights measured above the sampled terrain.
const VIEWS := {
	"gate_to_rows":[[115,1.68,27],[106,1.4,72],64.],
	"store_queue":[[95,1.65,52],[90,1.,45],60.],
	"shift_street":[[114,1.68,73],[81,1.7,73],69.],
	"ruin_front":[[75,1.68,74],[77,1.3,62],58.],
	"cabin_front":[[87,1.68,72],[90,1.7,84],59.],
	"bunk_houses":[[116,1.68,116],[103,1.4,101],65.],
	"ridge_walk":[[81,1.68,-107],[62,1.9,-118],61.],
	"factory_and_block":[[160,65,152],[104,2,32],65.]
}


static func capture(tree: SceneTree, game, site) -> bool:
	if DisplayServer.get_name()=="headless" or not site.done or not site.has_node("CompanyStore"):
		return false
	var folder := "user://taylor-review-"+str(Time.get_unix_time_from_system()).replace(".","-")
	if DirAccess.make_dir_absolute(folder)!=OK:
		return false
	var stream = game.corridor.sectors
	var previous := tree.root.get_camera_3d()
	var camera := Camera3D.new()
	game.get_parent().add_child(camera)
	camera.far = 1500.
	camera.make_current()
	var layers := []
	for layer in tree.current_scene.find_children("*","CanvasLayer",true,false):
		if layer.visible:
			layers.append(layer)
			layer.hide()
	var weapon = game.player.get_node("Eyes/WeaponView")
	var shown: bool = weapon.visible
	weapon.hide()
	tree.root.disable_3d = false
	var ok := true
	for key: String in VIEWS:
		var pose: Array = VIEWS[key]
		camera.global_position = stream.location("wattz",pose[0])
		camera.look_at(stream.location("wattz",pose[1]))
		camera.fov = pose[2]
		camera.reset_physics_interpolation()
		await tree.physics_frame
		for i in 5:
			RenderingServer.force_draw(true,1./60.)
			await tree.process_frame
		var frame := tree.root.get_texture().get_image()
		if not frame or frame.is_empty() or frame.save_png(folder.path_join(key+".png"))!=OK:
			ok = false
			break
	tree.root.disable_3d = true
	camera.free()
	if previous:
		previous.make_current()
	for layer in layers:
		layer.show()
	weapon.visible = shown
	print("TAYLOR private review ",folder," saved=",ok)
	return ok
