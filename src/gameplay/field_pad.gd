extends RefCounted

const TABS := ["Inventory","Resources","Perks","Quests","Settings"]
var game
var items := {}
var bodies := {}
var junk := []
var tab := -1
var cursor := 0
var selected_resource := 0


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
		if not Visuals.mount(body,spec):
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
	game.notify(items[id].name+"   •   Tab to scrap")
	return true


func scrap_junk() -> bool:
	if not game.bag.scrap(junk.map(func(id): return items[id].yields),game.progress.bonus("metal")):
		return false
	junk.clear()
	return true


func open(index: int) -> void:
	if game.hp <= 0:
		return
	game.yard.select(-1)
	tab = posmod(index,TABS.size())
	var tabs := PackedStringArray()
	for i in TABS.size():
		tabs.append(("[ %s ]" if i==tab else "%s") % TABS[i])
	var lines := PackedStringArray(["FIELD PAD     /     BRAZOS BONEYARD","   ".join(tabs),""])
	match tab:
		0:
			lines.append("%s     •     %d rounds     •     %d caps" % [game.weapon.name,game.bag.count("ammo"),game.bag.count("caps")])
			for id in junk:
				lines.append(items[id].name+"   /   unsorted")
			lines.append("Food %d    Water %d" % [game.bag.count("food"),game.bag.count("water")])
		1:
			for id in InventoryState.RESOURCES:
				lines.append("%s %s      %d" % [">" if id==InventoryState.RESOURCES[selected_resource] else "",id.capitalize(),game.bag.count(id)])
			lines.append("Up / Down    Select      R    Drop one at POI")
		2:
			var stats = game.progress
			lines.append("Level %d    •    %d XP    •    %d points" % [stats.level(),stats.xp,stats.points()])
			var ids: Array = stats.catalog.keys()
			cursor = posmod(cursor,ids.size())
			for i in range(cursor/6*6,cursor/6*6+6):
				if i>=ids.size():
					break
				var perk: Dictionary = stats.catalog[ids[i]]
				lines.append("%s %s     Lv %d    %s +%d   %s" % [">" if i==cursor else "",perk.name,perk.level,perk.effect.capitalize(),perk.amount,"Owned" if ids[i] in stats.perks else ""])
			lines.append("Up / Down   Browse     Enter   Unlock")
		3:
			cursor = posmod(cursor,game.story.quests.size())
			lines.append_array(game.story.journal(cursor))
		4:
			var settings = game.get_parent().garden
			lines.append("Forward+   "+settings.LEVELS[settings.level]+"    /    G quality    Enter scaling")
			lines.append("FSR 2 Quality    70%" if game.get_parent().garden.quality else "Native    100%")
			lines.append("Reflections    Half resolution" if settings.level else "Reflections    Off")
	if tab<2:
		lines.append("X   Scrap junk      H   Eat      J   Drink")
	lines.append("\nQ / E    Change tab       Tab    Close")
	game.modal = "\n".join(lines)


func input_key(key: int) -> void:
	match key:
		KEY_ESCAPE,KEY_TAB:
			tab = -1
			game.modal = ""
			return
		KEY_Q: tab -= 1
		KEY_E: tab += 1
		KEY_UP,KEY_DOWN:
			var step := 1 if key==KEY_DOWN else -1
			if tab==1:
				selected_resource = posmod(selected_resource+step,InventoryState.RESOURCES.size())
			else:
				cursor += step
		KEY_R:
			if tab==1:
				game.saves.drop(InventoryState.RESOURCES[selected_resource])
		KEY_G:
			if tab==4:
				game.get_parent().garden.cycle_level()
		KEY_ENTER:
			if tab==3:
				game.story.track(cursor)
			if tab==4:
				var garden = game.get_parent().garden
				garden.apply_quality(not garden.quality,true)
			if tab==2:
				game.pick_perk(game.progress.catalog.keys()[cursor])
		KEY_X: scrap_junk()
		KEY_H: game.consume("food")
		KEY_J: game.consume("water")
	open(tab)
