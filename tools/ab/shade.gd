extends RefCounted
var placed := false
func set_on(tree, zone, on: bool) -> void:
	var game = zone.get_node("Game")
	var shade = game.get_node_or_null("GroundShade")
	if not shade:
		print("AB no shade on this renderer")
		return
	if not placed:
		placed = true
		for at in [Vector3(-5,.05,-27),Vector3(-3,.05,-29),Vector3(-4.2,.05,-25.5)]:
			game.spawn_enemy(String(game.enemies.keys()[0]),at)
		game.yard.construct("crate_box",Vector3(-2.5,0,-26),80)
		game.yard.construct("generator",Vector3(-6,0,-28),80)
		for i in 3:
			await tree.physics_frame
	# Time stands still in this tool, so ask for the rows by hand.
	shade.gather()
	shade.tick = 6
	shade.draw()
	shade.visible = on
	if on:
		for i in mini(shade.multimesh.visible_instance_count,8):
			var pose: Transform3D = shade.global_transform*shade.multimesh.get_instance_transform(i)
			print("AB shade row ",i," at ",pose.origin.snappedf(.01)," made ",shade.multimesh.get_instance_custom_data(i))
