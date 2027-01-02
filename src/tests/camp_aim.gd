extends "res://tests/first_watch_checkpoint.gd"
# Stand all round each thing at the camp on the first night, look straight at it, and read what E would do.


func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	if not check(await launch("new") and await register(),"first night begins"):
		quit(1)
		return
	var p = game.player
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var form := CapsuleShape3D.new()
	form.height = 1.7
	form.radius = .3
	var rows := {}
	var ids: Array = watch.camp.posts.keys()
	for id in ids:
		if not watch.camp.usable(id):
			continue
		var tally := {}
		var heights: Array = [.25,.45,.69,.95] if id=="fire" else [0.]
		for high in heights:
			var spot: Vector3 = watch.camp.aim_at(id)
			if id=="fire":
				spot.y = watch.camp.fire.global_position.y+high
			for far in [1.3,1.8,2.3,2.7]:
				for i in 24:
					var at := Vector3(spot.x,0,spot.z)+Vector3(far,0,0).rotated(Vector3.UP,TAU*i/24)
					var ask := PhysicsShapeQueryParameters3D.new()
					ask.shape = form
					ask.transform.origin = at+Vector3.UP*.95
					ask.exclude = [p.get_rid()]
					if space.intersect_shape(ask,1):
						continue
					p.global_position = at+Vector3.UP*.02
					face(spot)
					p.force_update_transform()
					var got: String = watch.field.target()
					tally[got] = tally.get(got,0)+1
			if id=="fire":
				print("AIM fire at %.2f m: %s"%[high,tally])
				rows["fire %.2f"%high] = tally
				tally = {}
		if id!="fire":
			print("AIM %s: %s"%[id,tally])
	quit()
