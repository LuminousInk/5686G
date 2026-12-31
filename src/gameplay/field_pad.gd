extends RefCounted

const TABS := ["Inventory","Resources","Perks","Quests","Settings","Yard"]
var game
var items := {}
var bodies := {}
var junk := []
var tab := -1
var cursor := 0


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
		return false
	junk.clear()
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
	tab = posmod(index,TABS.size())
	cursor = posmod(cursor,row_count())
	game.modal = "FIELD PAD / "+TABS[tab]


func row_count() -> int:
	return [game.armory.weapons.size()+2+junk.size(),InventoryState.RESOURCES.size(),game.progress.catalog.size(),maxi(1,PadPages.known(game).size()),GameSettings.ROWS.size(),YardPage.rows(game).size()][tab]


# Equip a listed weapon or use the selected supply.
func use_row() -> void:
	var arms: int = game.armory.weapons.size()
	if cursor<arms:
		GunShelf.select(game,cursor)
	elif cursor<arms+2:
		game.consume(["food","water"][cursor-arms])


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


func input_key(key: int) -> void:
	game.sounds.cue("move" if key in [KEY_UP,KEY_DOWN] else "click")
	if tab==4 and key in [KEY_LEFT,KEY_RIGHT,KEY_ENTER]:
		setting_nudge(GameSettings.ROWS[cursor][0],-1 if key==KEY_LEFT else 1)
		return
	match key:
		KEY_ESCAPE,KEY_TAB:
			tab = -1
			game.modal = ""
			return
		KEY_Q,KEY_LEFT:
			tab -= 1
			cursor = 0
		KEY_E,KEY_RIGHT:
			tab += 1
			cursor = 0
		KEY_UP: cursor -= 1
		KEY_DOWN: cursor += 1
		KEY_ENTER:
			if tab==0:
				use_row()
			elif tab==2:
				game.pick_perk(game.progress.catalog.keys()[cursor])
			elif tab==5:
				if YardPage.enter(game,cursor):
					return
			elif tab==3 and PadPages.known(game) and not game.story.finished(PadPages.known(game)[cursor]):
				game.story.tracked = PadPages.known(game)[cursor]
		KEY_R:
			if tab==1:
				game.saves.drop(InventoryState.RESOURCES[cursor])
		KEY_X: scrap_junk()
		KEY_H: game.consume("food")
		KEY_J: game.consume("water")
	open(tab)
