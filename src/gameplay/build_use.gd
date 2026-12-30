extends RefCounted

# Pieces that do something in play: doors, beds and pumps. Also puts a saved settlement back.
var yard
var rested := -1


func _init(owner) -> void:
	yard = owner


func swing(body: StaticBody3D) -> bool:
	if body.get_meta("moving",false):
		return false
	var open: bool = not body.get_meta("open",false)
	var turn := deg_to_rad(body.get_meta("turn"))
	var p: FPSController = yard.game.player
	var middle := body.position+Vector3(.525,0,0).rotated(Vector3.UP,turn)
	if not open and absf(p.position.y-body.position.y)<2 and Vector2(p.position.x-middle.x,p.position.z-middle.z).length()<.75:
		yard.feel.refuse("Step clear of the door")
		return false
	# The leaf always opens away from whoever pushes it.
	var side := signf((p.position-body.position).rotated(Vector3.UP,-turn).z)
	body.set_meta("open",open)
	yard.layout += 1
	body.set_meta("moving",true)
	body.collision_layer = 0
	var goal := turn+(1.75*(side if side else 1.0) if open else 0.0)
	var tween := body.create_tween()
	tween.tween_property(body,"rotation:y",goal,.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func():
		body.collision_layer = 1 if yard.placed.get(body.get_meta("at"))==body and body.visible else 0
		body.set_meta("moving",false))
	yard.defense.changed = true
	yard.feel.tick()
	return true


func can_rest() -> bool:
	var game = yard.game
	return not yard.defense.active and rested!=yard.defense.completed and game.hp>0 and game.hp<game.progress.max_hp()


func rest() -> bool:
	if not can_rest():
		return false
	rested = yard.defense.completed
	yard.game.hp = yard.game.progress.max_hp()
	yard.game.notify("Rested   ·   Health restored")
	return true


# Powered pumps fill bottles while a wave is held.
func pump() -> void:
	var water := 0
	for body in yard.placed.values():
		if body.get_meta("powered",false):
			water += int(yard.specs[body.get_meta("piece")].water_per_day)
	water = mini(water,yard.game.bag.limit("water")-yard.game.bag.count("water"))
	if water>0:
		yard.game.bag.exchange({"water":water})


# Where each saved piece goes. The yard may have changed since, so a blocked loose piece shifts a little.
# Vector3.INF sends it to the workshop stock. Nothing is lost and nothing refuses the save.
func fit(rows: Array) -> Array:
	var spots := []
	var solid := []
	# A boxcar gate keeps its original reserved passage envelope in either row order.
	var gate_boxes:=[]
	for row in rows:
		if row.building_id=="boxcar_gate":
			gate_boxes.append(BuildBook.boxes("boxcar_gate",Vector3(row.x,row.y,row.z),row.turn))
	for row in rows:
		var id: String = row.building_id
		var at := Vector3(row.x,row.y,row.z)
		var found := Vector3.INF
		var frame := id in BuildBook.FRAME
		if id=="boxcar_gate":
			var gate_clear:bool=yard.gate_site(at,true,row.turn)=="" and not solid.any(func(other): return BuildBook.meet(BuildBook.boxes(id,at,row.turn),other))
			spots.append(at if gate_clear else Vector3.INF)
			if gate_clear:solid.append(BuildBook.boxes(id,at,row.turn))
			continue
		for shift in shifts() if at.y<.02 and not frame else [Vector3.ZERO]:
			var flat := Vector2(at.x+shift.x,at.z+shift.z).length()
			if flat>31 or flat<8.6 or (not frame and yard.obstruction(id,at+shift,row.turn,true)):
				continue
			var mine := BuildBook.boxes(id,at+shift,row.turn,-.01)
			if gate_boxes.any(func(other): return BuildBook.meet(mine,other)):
				continue
			if shift and solid.any(func(other): return BuildBook.meet(mine,other)):
				continue
			found = at+shift
			break
		spots.append(found)
		if found!=Vector3.INF:
			solid.append(BuildBook.boxes(id,found,row.turn))
	return spots


static func shifts() -> Array:
	var list := [Vector3.ZERO]
	for reach in [.25,.5,.75,1.0]:
		for i in 8:
			list.append(Vector3(reach,0,0).rotated(Vector3.UP,i*TAU/8).snapped(Vector3(.001,.001,.001)))
	return list


func rebuild(rows: Array, spots: Array, wires: Array, stock: Dictionary) -> void:
	yard.clear()
	yard.edit.stock.clear()
	for id in stock:
		for hp in stock[id]:
			yard.edit.shelve(id,int(hp))
	for i in rows.size():
		if spots[i]==Vector3.INF or yard.placed.has(spots[i]):
			spots[i] = Vector3.INF
			yard.edit.shelve(rows[i].building_id,int(rows[i].hp))
		else:
			yard.construct(rows[i].building_id,spots[i],int(rows[i].hp),rows[i].turn,bool(rows[i].get("opened",false)))
	for row in wires:
		if spots[row[0]]!=Vector3.INF and spots[row[1]]!=Vector3.INF:
			yard.grid.connect_wire(spots[row[0]],spots[row[1]])
	yard.edit.settle()

