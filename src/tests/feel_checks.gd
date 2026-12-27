extends RefCounted


static func ticks(game, count: int) -> void:
	for i in count:
		await game.get_tree().physics_frame


# One pass through Gate A2: shoot, wound, kill, drive, fire the roof gun, pause and change a setting.
static func run(game) -> bool:
	var player: FPSController = game.player
	var arm = game.armory
	var faults := PackedStringArray()
	var need := func(good: bool, what: String): if not good: faults.append(what)
	game.modal = ""
	player.position = Vector3(1,.003,15)
	player.rotation.y = 0
	player.camera.rotation.x = 0
	arm.equip(0)
	game.bag.exchange({"ammo":40})
	game.rounds = 12
	game.delay = 0
	game.ap = 100
	var foe = game.spawn_enemy("raider",Vector3(1,0,9))
	var landed := []
	var marks := []
	arm.vfx.arrived.connect(func(kind, _at): landed.append(kind))
	arm.struck.connect(func(kind): marks.append(kind))
	await ticks(game,3)
	arm.bloom = 0
	arm.kick = 0
	need.call(is_zero_approx(arm.spread()),"first shot is exact")
	need.call(game.shoot() and game.shake.trauma>0 and arm.spread()>0,"shot kicks and opens the reticle")
	var skin: MeshInstance3D = foe.find_children("*","MeshInstance3D",true,false)[0]
	need.call(marks.size()==1 and arm.mark_left>0 and skin.material_overlay!=null,"hit mark and flash")
	await ticks(game,12)
	need.call("blood" in landed,"tracer arrived")
	need.call(game.hud.labels.ammo.text.begins_with("11 /"),"ammo readout")
	need.call(game.hud.labels.foe.text==game.enemies.raider.name and game.hud.art.foe<1,"enemy bar")
	# The head mark changes the cue, never the damage.
	var before := int(foe.get_meta("hp"))
	arm.confirm(foe,foe.global_position+Vector3.UP*1.8,5)
	need.call(marks[-1]=="head" and int(foe.get_meta("hp"))==before-5,"head mark")
	arm.confirm(foe,foe.global_position+Vector3.UP,500)
	need.call(marks[-1]=="kill" and not game.targets.has(foe),"kill mark")
	arm.aiming = true
	await ticks(game,30)
	need.call(arm.view.aim>.8 and not game.hud.art.sight,"sights replace the reticle")
	arm.aiming = false
	need.call(await drive(game),"vehicle readout and roof gun")
	need.call(menus(game),"menus")
	for fault in faults:
		print("A2 fault: ",fault)
	return faults.is_empty()


static func drive(game) -> bool:
	var car = game.car
	game.spawn_car()
	car.mounts.roof_mount = "heavy_mg"
	game.player.position = car.position+Vector3(1.6,-.53,0)
	if not car.enter_vehicle():
		return false
	await ticks(game,4)
	var ok: bool = "km/h" in game.hud.labels.ammo.text and "Hull" in game.hud.labels.ap.text and game.hud.art.heat>=0
	car.look(Vector2(-.6,0))
	await ticks(game,40)
	ok = ok and absf(car.gunner.yaw)>.3 and car.fire_vehicle_weapon("roof_mount") and car.gunner.heat>0
	ok = ok and DriveFeel.GROUND.dirt[1]<DriveFeel.GROUND.pavement[1]
	ok = ok and car.exit_vehicle()
	await ticks(game,2)
	return ok and "km/h" not in game.hud.labels.ammo.text and "AP" in game.hud.labels.ap.text


static func menus(game) -> bool:
	var shell: GameShell = game.shell
	shell.open("pause")
	var ok: bool = game.get_tree().paused and shell.opened()
	shell.open("settings")
	var fsr: bool = game.get_parent().garden.quality
	GameSettings.nudge(game,"fsr",1)
	ok = ok and game.get_parent().garden.quality!=fsr and shell.values.has("fsr_scale")
	GameSettings.nudge(game,"fsr",1)
	ok = ok and game.get_parent().garden.quality==fsr
	shell.close()
	shell.feel_panel.toggle()
	Feel.live.recoil = 2
	shell.feel_panel.reset()
	ok = ok and is_equal_approx(Feel.live.recoil,Feel.shipped.recoil) and Feel.sliders().size()>8
	shell.feel_panel.toggle()
	return ok and not game.get_tree().paused and not shell.opened()
