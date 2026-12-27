extends RefCounted

const TABS := ["Inventory","Resources","Perks","Quests","Settings","Map"]
const Stock = preload("res://world/model_stock.gd")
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
		var contents := Stock.place(body,71,Vector3.ZERO,-.12 if row.id=="toolbox" else 2.95,.658,81.)
		if not contents and not Visuals.mount(body,spec):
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
	cursor = posmod(cursor,row_count())
	game.modal = "FIELD PAD / "+TABS[tab]


func row_count() -> int:
	return [game.armory.weapons.size()+2+junk.size(),InventoryState.RESOURCES.size(),game.progress.catalog.size(),game.story.quests.size(),GameSettings.ROWS.size(),game.progress.beacons.size()][tab]


# Equip a listed weapon or use the selected supply.
func use_row() -> void:
	var arms: int = game.armory.weapons.size()
	if cursor<arms:
		game.armory.equip(cursor)
	elif cursor<arms+2:
		game.consume(["food","water"][cursor-arms])


func input_key(key: int) -> void:
	game.sounds.cue("move" if key in [KEY_UP,KEY_DOWN] else "click")
	if tab==4 and key in [KEY_LEFT,KEY_RIGHT,KEY_ENTER]:
		GameSettings.nudge(game,GameSettings.ROWS[cursor][0],-1 if key==KEY_LEFT else 1)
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
			elif tab==3:
				game.story.track(cursor)
			elif tab==5:
				var id: String = game.progress.beacons[cursor]
				if game.corridor.travel(id):
					game.modal = ""
					tab = -1
					return
				game.notify("Travel unavailable during combat")
			elif tab==2:
				game.pick_perk(game.progress.catalog.keys()[cursor])
		KEY_R:
			if tab==1:
				game.saves.drop(InventoryState.RESOURCES[cursor])
		KEY_X: scrap_junk()
		KEY_H: game.consume("food")
		KEY_J: game.consume("water")
	open(tab)
