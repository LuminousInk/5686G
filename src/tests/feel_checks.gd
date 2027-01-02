extends RefCounted


static func ticks(game, count: int) -> void:
	for i in count:
		await game.get_tree().physics_frame


# One pass through Gate A2: shoot, wound, kill, drive, fire the roof gun, pause and change a setting.
static func run_legacy(game) -> bool:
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
	need.call(game.hud.labels.ammo.text=="11/%d" % game.bag.count(game.weapon.ammo_id),"ammo readout")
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
	ok = ok and absf(car.guns.yaw)>.3 and car.fire_vehicle_weapon("roof_mount") and car.guns.heat.roof_mount>0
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
	var prior := int(GameSettings.value("visual_preset"))
	var quality := GameSettings.value("quality")
	var preset_button: Button = shell.values.get("visual_preset",null)
	if preset_button:
		preset_button.pressed.emit()
		if GameSettings.visual_available():
			# Round the whole list and back to where it started.
			var presets := GameSettings.VISUAL_PRESETS.size()
			for turn in range(1,presets+1):
				var expected := (prior+turn)%presets
				ok = ok and int(GameSettings.value("visual_preset"))==expected and game.visual_preset==expected
				if game.visual_preset==1 and (DisplayServer.get_name()=="headless" or Picture.simple()):
					ok = ok and GameSettings.text("visual_preset")=="Hyperrealism color"
				if turn<presets:
					preset_button.pressed.emit()
		else:
			ok = ok and int(GameSettings.value("visual_preset"))==prior and game.visual_preset==prior and GameSettings.visual_unavailable
		ok = ok and GameSettings.value("quality")==quality
		GameSettings.visual_unavailable = false
	else:
		ok = false
	shell.close()
	shell.feel_panel.toggle()
	Feel.live.recoil = 2
	shell.feel_panel.reset()
	ok = ok and is_equal_approx(Feel.live.recoil,Feel.shipped.recoil) and Feel.sliders().size()>8
	shell.feel_panel.toggle()
	return ok and not game.get_tree().paused and not shell.opened()


# Both callers remain valid: legacy isolated gate and Claude scene callback gate.
static func run(game, check: Callable = Callable()) -> bool:
	if check.is_valid():
		await run_claude(game,check)
		return true
	return await run_legacy(game)

# One pass through the gun feel: an exact first shot, kick, flash, tracer, head and kill marks, and holes that clear.


static func run_claude(game, check: Callable) -> void:
	var arm = game.armory
	var tree: SceneTree = game.get_tree()
	var player: FPSController = game.player
	var stance := player.transform
	var pitch: float = player.camera.rotation.x
	var kept := [game.bag.count("ammo"),game.rounds,game.ap,arm.weapons.find(game.weapon)]
	player.position = Vector3(1,.003,15)
	player.rotation.y = 0
	player.camera.rotation.x = 0
	arm.equip(1)
	game.rounds = 6
	game.delay = 0
	game.ap = 100
	var foe = game.spawn_enemy("raider",Vector3(1,0,9))
	var landed := []
	arm.vfx.arrived.connect(func(kind, _at): landed.append(kind))
	for i in 3:
		await tree.physics_frame
	arm.bloom = 0
	arm.kick = 0
	player.velocity = Vector3.ZERO
	var exact: bool = is_zero_approx(arm.spread())
	var fired: bool = game.shoot()
	var skins: Array = foe.find_children("*","MeshInstance3D",true,false)
	check.call(exact and fired and game.shake.trauma>0 and arm.spread()>0,"a first shot is exact, then the reticle opens")
	check.call(arm.mark_left>0 and int(foe.get_meta("hp"))<45 and skins[0].material_overlay!=null and "blood" in landed,"a wounded enemy flashes and bleeds")
	var before := int(foe.get_meta("hp"))
	arm.confirm(foe,foe.global_position+Vector3.UP*1.8,5)
	var head: bool = arm.mark=="head" and int(foe.get_meta("hp"))==before-5
	arm.confirm(foe,foe.global_position+Vector3.UP,500)
	check.call(head and arm.mark=="kill" and not game.targets.has(foe),"head and kill marks change the cue, not the damage")
	arm.vfx.hole("stone",Vector3(1,1,9),Vector3.BACK)
	var made: int = arm.vfx.holes.multimesh.visible_instance_count
	arm.vfx.clear()
	check.call(made>0 and arm.vfx.holes.multimesh.visible_instance_count==0,"bullet holes clear with the yard")
	var held: int = game.yard.defense.completed
	var spare := [arm.clips.duplicate(),arm.upgrades.duplicate(true)]
	arm.equip(0)
	for id in arm.clips:
		arm.clips[id] = 0
		arm.upgrades[id] = []
	var owed := []
	var told: Dictionary = game.story.marks.duplicate()
	for id in GunShelf.STORY:
		game.story.marks.erase(id)
	for wave in [0,1,5]:
		game.yard.defense.completed = wave
		owed.append(range(arm.weapons.size()).map(func(i): return GunShelf.owed(game,i)))
	check.call(owed==[[0,1,2,3,5],[0,0,1,2,4],[0,0,0,0,0]],"guns are earned by raids held")
	game.yard.defense.completed = 0
	game.story.marks["raid_prologue"] = true
	check.call(GunShelf.owed(game,1)==0 and GunShelf.owed(game,2)==1,"the story's raids earn guns too")
	game.story.marks = told
	game.yard.defense.completed = held
	arm.clips = spare[0]
	arm.upgrades = spare[1]
	arm.equip(kept[3])
	game.rounds = kept[1]
	game.ap = kept[2]
	player.transform = stance
	player.camera.rotation.x = pitch
	foe.queue_free()
	await tree.physics_frame
