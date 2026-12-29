extends "res://tests/brazos_cutout.gd"

var folder:=OS.get_environment("RELOAD_DIR")
var writing:=OS.get_environment("WRITE_PRIOR")=="1"
var world
var actor
var car

func position_at(x:float,z:float,h:float) -> Vector3:
	return world.sectors.location("nukees",[x,h,z])

func ready_here() -> bool:
	world.refresh(car.position if car.driving else actor.position)
	for i in 6400:
		await physics_frame
		if i>110 and world.sectors.loaded.has("nukees") and not world.sectors.busy() and (actor.is_on_floor() or car.driving):
			return true
	return false

func observe(driving:bool) -> bool:
	var filename = folder+("/buggy.save" if driving else "/standing.save")
	game.saves.slot=filename
	if writing:
		if driving:
			actor.position=car.position+Vector3(1.6,-.52,0)
			if not car.enter_vehicle():return false
			car.position=position_at(115.5,-34,.68)
			car.rotation=Vector3.ZERO
			car.linear_velocity=Vector3.ZERO
			car.angular_velocity=Vector3.ZERO
			car.drive(Vector2.ZERO,true)
		else:
			actor.position=position_at(109,-33,.87)
			actor.velocity=Vector3.ZERO
		if not await ready_here():return false
		if driving:
			if game.saves.save_game() or not car.exit_vehicle():return false
			for i in 28:await physics_frame
		if not game.saves.save_game():
			printerr("Normal save refused ",filename)
			return false
	else:
		if not game.saves.load_game():
			printerr("Failed to restore ",filename)
			return false
		if car.driving:return false
		if not await ready_here():return false
		if driving:
			print("Driver distance after reload ",actor.position.distance_to(car.position))
			if not car.enter_vehicle():return false
			car.drive(Vector2.ZERO,true)
	var sample: Vector3=car.position if driving else actor.position
	var local:Vector3=sample-world.position
	var clearance:float=sample.y-world.relief.grade(local.x,local.z)
	var target:=position_at(115.5,-34,0) if driving else position_at(109,-33,0)
	var drift=Vector2(sample.x,sample.z).distance_to(Vector2(target.x,target.z))
	print("Saved" if writing else "Restored"," driving=",driving," pose=",sample," clearance=",clearance," drift=",drift)
	if drift>.85 or absf(clearance)>(1. if driving else .06):return false
	if not writing:
		if driving:
			var hp=car.hp
			for i in 110:
				await physics_frame
				car.drive(Vector2(0,.5))
			car.drive(Vector2.ZERO,true)
			print("Distance after restore ",sample.distance_to(car.position))
			if hp!=car.hp or sample.distance_to(car.position)<2.:return false
		else:
			var end=position_at(109,-24,0)
			if not await walk(Vector2(end.x,end.z),null,true):return false
	return true

func run() -> void:
	if not folder.is_absolute_path() or not DirAccess.dir_exists_absolute(folder):
		printerr("Set RELOAD_DIR to an absolute path to a scratch directory")
		quit(2)
		return
	if writing and (FileAccess.file_exists(folder+"/standing.save") or FileAccess.file_exists(folder+"/buggy.save")):
		printerr("Use a fresh scratch directory")
		quit(2)
		return
	var zone=load("res://main.tscn").instantiate()
	root.add_child(zone)
	for i in 15:await physics_frame
	game=zone.get_node("Game")
	world=game.corridor
	actor=game.player
	car=game.car
	for child in actor.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode=Node.PROCESS_MODE_DISABLED
	var good=await observe(false)
	if good:good=await observe(true)
	print("Save comparison ",good)
	quit(0 if good else 1)
