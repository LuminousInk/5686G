extends RefCounted

const TABS := ["Inventory","Resources","Perks","Quests","Settings","Yard"]
var game
var items := {}
var bodies := {}
var junk := []
var tab := -1
var cursor := 0
# Transient display state. Only the unprocessed junk IDs belong in the save.
var receipt := ""
var revision := 0
var controller := false


func _init(session) -> void:
	game = session
	var spec: Dictionary = game.data("assets/archive_manifest").slots.junk
	for row in game.data("items/consumables_loot").pickups:
		items[row.id] = row
		var body := StaticBody3D.new()
		game.add_child(body)
		body.position = Vector3(row.position[0],0,row.position[1])
		body.set_meta("pickup",row.id)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(.68,.46,.44)
		shape.shape = box
		shape.position.y = .23
		body.add_child(shape)
		if not Visuals.mount(body,{"mesh_path":"res://archive/prop/salvage_crate.gltf"}) and not Visuals.mount(body,spec):
			for y in [.2,.43]:
				var part := MeshInstance3D.new()
				var mesh := BoxMesh.new()
				mesh.size = Vector3(.68,.4,.44) if y < .4 else Vector3(.7,.06,.46)
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color("4b5843" if y<.4 else "c39442")
				mesh.material = mat
				part.mesh = mesh
				part.position.y = y
				body.add_child(part)
		bodies[row.id] = body


func restore(pending: Array) -> void:
	junk = pending.duplicate()
	for id in bodies:
		bodies[id].visible = not game.looted.has(id)
		bodies[id].collision_layer = 1 if bodies[id].visible else 0


func collect(id: String) -> bool:
	if not items.has(id) or game.looted.has(id) or game.player.position.distance_to(bodies[id].position)>4:
		return false
	game.looted[id] = true
	junk.append(id)
	restore(junk)
	var hint := "Tab to scrap"
	if game.watch and game.convoy.active():
		hint = "PAD to scrap" if Front.touch else "I to scrap"
	game.notify(items[id].name+"   •   "+hint)
	# One successful pickup; active First Watch keeps the panel-sounds preference.
	if game.watch and game.convoy.active():
		game.watch.cue("salvage")
	elif is_instance_valid(game.score) and game.score.able("pickup"):
		game.score.bank.play("pickup")
	return true


func scrap_junk() -> bool:
	var before: int = game.bag.count("metal_scrap")
	var extra: int = game.progress.bonus("metal")
	if not game.bag.scrap(junk.map(func(id): return items[id].yields),extra):
		receipt = "No junk to scrap" if junk.is_empty() else PadPages.scrap_preview(game).shortage
		if receipt.is_empty():
			receipt = "Could not scrap. Junk kept."
		return false
	junk.clear()
	if tab==0:
		cursor = mini(cursor,row_count()-1)
	receipt = "Scrapped all   +%d metal" % (game.bag.count("metal_scrap")-before)
	if extra>0:
		game.notify("Junk scrapped  /  +%d metal (includes +%d bonus)" % [game.bag.count("metal_scrap")-before,extra])
	return true


func open(index: int) -> void:
	if game.hp <= 0:
		return
	# Reading the Field Pad must not drop the tutorial wire already held in
	# ordinary interaction mode. Build tools and all other modal exits still
	# cancel through the existing yard selection authority.
	var held: Vector3 = game.yard.grid.selected
	var source = game.yard.placed.get(held)
	var lesson_wire: bool = game.yard.selected<0 and not game.yard.defense.active and is_instance_valid(game.director) and is_instance_valid(game.director.opening) and game.director.opening.wiring() and held!=Vector3.INF and is_instance_valid(source) and source.get_meta("piece","")=="generator" and source.get_meta("at",Vector3.INF)==held
	if not lesson_wire:
		game.yard.select(-1)
	controller = game.watch!=null and game.watch.overlay.pad
	change_tab(index)


func change_tab(index: int) -> void:
	tab = posmod(index,TABS.size())
	cursor = maxi(0,game.armory.weapons.find(game.weapon)) if tab==0 else 0
	game.modal = "FIELD PAD / "+TABS[tab]
	receipt = ""
	revision += 1
	cue()


func select_row(index: int) -> void:
	cursor = posmod(index,row_count())
	receipt = ""
	revision += 1
	cue(true)


func cue(moved := false) -> void:
	# The physical switchgear already sounds on each page and row change.
	if game.wrist.up() and (moved or game.wrist.seen.x!=tab):
		return
	if game.watch:
		game.watch.cue("step" if moved else "click")
	else:
		game.sounds.cue("move" if moved else "click")


func row_count() -> int:
	match tab:
		0: return game.armory.weapons.size()+2+junk.size()
		1: return InventoryState.RESOURCES.size()
		2: return game.progress.catalog.size()
		3: return maxi(1,PadPages.known(game).size())
		4: return GameSettings.ROWS.size()
		5: return YardPage.rows(game).size()
	return 0


func use_supply(id: String) -> void:
	var food := id=="food"
	var stat := "HP" if food else "AP"
	var before: int = game.hp if food else game.ap
	if game.consume(id):
		var gained: int = (game.hp if food else game.ap)-before
		receipt = "+%d %s   %d %s left" % [gained,stat,game.bag.count(id),id]
	else:
		receipt = "No "+id+" left" if not game.bag.count(id) else stat+" already full"


# Equip a listed weapon or use the selected supply.
func use_row() -> void:
	var arms: int = game.armory.weapons.size()
	if cursor<arms:
		if game.armory.weapons[cursor].id==game.weapon.id:
			receipt = "Already equipped"
		elif GunShelf.select(game,cursor):
			receipt = "Equipped   "+game.weapon.name
		else:
			receipt = PadPages.weapon_lock(game,cursor)
	elif cursor<arms+2:
		use_supply(["food","water"][cursor-arms])
	else:
		receipt = "Choose Scrap all to salvage"


func setting_text(id: String) -> String:
	if game.front:
		if id=="sensitivity":
			return "%.1f" % game.front.feel
		if id=="quality":
			return Front.LEVELS[game.front.level]
	return GameSettings.text(id)


func setting_nudge(id: String, way: int) -> void:
	# Front and the stock shell use their existing independent input authorities.
	if game.front:
		if id=="sensitivity":
			game.front.feel = clampf(game.front.feel+way*.1,.2,4.0)
			game.front.store()
			return
		if id=="quality":
			game.front.level = posmod(game.front.level+way,Front.LEVELS.size())
			game.front.apply()
			game.front.store()
			return
	GameSettings.nudge(game,id,way)


func close() -> void:
	tab = -1
	game.modal = ""
	receipt = ""
	revision += 1


func input_key(key: int) -> void:
	if tab<0:
		return
	if key in [KEY_ESCAPE,KEY_TAB] or (key==KEY_I and game.watch):
		if not game.wrist.up():
			cue()
		close()
		return
	if key==KEY_KP_ENTER:
		key = KEY_ENTER
	if tab==4 and key in [KEY_LEFT,KEY_RIGHT,KEY_ENTER]:
		setting_nudge(GameSettings.ROWS[cursor][0],-1 if key==KEY_LEFT else 1)
		receipt = ""
		revision += 1
		cue()
		return
	match key:
		KEY_Q,KEY_LEFT:
			change_tab(tab-1)
			return
		KEY_E,KEY_RIGHT:
			change_tab(tab+1)
			return
		KEY_UP:
			select_row(cursor-1)
			return
		KEY_DOWN:
			select_row(cursor+1)
			return
		KEY_Z:
			if not game.wrist.ready_to_show():
				return
			game.wrist.enlarged = not game.wrist.enlarged
			receipt = ""
		KEY_ENTER:
			if tab==0:
				use_row()
			elif tab==1 and controller and InventoryState.RESOURCES[cursor] in ["food","water"]:
				use_supply(InventoryState.RESOURCES[cursor])
			elif tab==2:
				var id: String = game.progress.catalog.keys()[cursor]
				receipt = "Perk unlocked" if game.pick_perk(id) else PadPages.perk_status(game.progress,id)
			elif tab==5:
				if YardPage.enter(game,cursor):
					return
				receipt = "Select a site in the yard"
			elif tab==3:
				var known := PadPages.known(game)
				if cursor<known.size() and PadPages.watch_record(game,known[cursor]):
					close()
					game.watch.open_record(1)
					return
				if cursor<known.size() and not game.story.finished(known[cursor]):
					game.story.tracked = known[cursor]
					receipt = "Following objective"
				else:
					receipt = "No active objective"
			else:
				return
		KEY_R:
			if tab!=1:
				return
			var id: String = InventoryState.RESOURCES[cursor]
			receipt = "None to drop" if not game.bag.count(id) else "No space to drop here"
			if game.saves.drop(id):
				receipt = "Dropped 1 "+PadPages.label(id)
		KEY_X: scrap_junk()
		KEY_H: use_supply("food")
		KEY_J: use_supply("water")
		_: return
	revision += 1
	cue()
