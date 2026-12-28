extends RefCounted

# Everything that changes standing pieces: stock, scrap, repair, moving and undo.
const STEPS := 8
var yard
var stock := {}
var history := []


func _init(owner) -> void:
	yard = owner


# Unsupported pieces drop into stock, never into nothing. Returns how many.
func settle() -> int:
	yard.support.refresh()
	var loose := []
	for point in yard.placed:
		if not yard.support.standing.has(point):
			loose.append(point)
	for point in loose:
		bank(point)
	return loose.size()


func bank(point: Vector3) -> void:
	var body: StaticBody3D = yard.placed[point]
	shelve(body.get_meta("piece"),int(body.get_meta("hp")))
	yard.erase(point)


func shelve(id: String, hp: int) -> void:
	if not stock.has(id):
		stock[id] = []
	stock[id].append(clampi(hp,1,int(yard.specs[id].max_hp)))
	stock[id].sort()


# Remember the yard before a change so one key takes it back.
func record() -> Dictionary:
	var rows := {}
	for point in yard.placed:
		var body: StaticBody3D = yard.placed[point]
		rows[point] = [body.get_meta("piece"),body.get_meta("turn"),int(body.get_meta("hp")),bool(body.get_meta("opened",false))]
	return {"rows":rows,"links":yard.grid.links.duplicate(),"stock":stock.duplicate(true),"bag":yard.game.bag.stock.duplicate()}


func commit(before: Dictionary, label: String) -> void:
	var pay := {}
	for id in InventoryState.RESOURCES:
		var gap: int = before.bag.get(id,0)-yard.game.bag.count(id)
		if gap:
			pay[id] = gap
	before.pay = pay
	before.label = label
	history.append(before)
	if history.size()>STEPS:
		history.pop_front()


func undo() -> bool:
	if yard.hand.carried():
		yard.hand.drop()
		return true
	if history.is_empty():
		yard.feel.refuse("Nothing to undo")
		return false
	var old: Dictionary = history.back()
	# A truck may have parked where a piece used to stand.
	for point in old.rows:
		var row: Array = old.rows[point]
		if not same(point,row) and yard.obstruction(row[0],point,row[1]):
			yard.feel.refuse("Something is in the way")
			return false
	if not yard.game.bag.exchange(old.pay):
		var full: bool = old.pay.keys().any(func(id): return old.pay[id]>yard.game.bag.limit(id)-yard.game.bag.count(id))
		yard.feel.refuse("No room for the refund" if full else "Those materials are already spent")
		return false
	history.pop_back()
	for point in yard.placed.keys():
		var body: StaticBody3D = yard.placed[point]
		if old.rows.has(point) and same(point,old.rows[point]):
			body.set_meta("hp",old.rows[point][2])
		else:
			yard.erase(point)
	for point in old.rows:
		if not yard.placed.has(point):
			if old.rows[point][0] in BuildBook.DECKS:
				lift_player(old.rows[point][0],point,old.rows[point][1])
			yard.construct(old.rows[point][0],point,old.rows[point][2],old.rows[point][1],old.rows[point][3])
	yard.grid.match_links(old.links)
	stock = old.stock
	yard.feel.tick()
	yard.game.notify("Undone   ·   "+old.label)
	return true


func same(point: Vector3, row: Array) -> bool:
	var body = yard.placed.get(point)
	return body!=null and row[0]==body.get_meta("piece") and row[1]==body.get_meta("turn") and row[3]==bool(body.get_meta("opened",false))


func put(id: String, point: Vector3, turn: float) -> bool:
	if BuildKits.has(id):
		return BuildKits.put(yard,id,point,turn)
	var before := record()
	var health := int(yard.specs[id].max_hp)
	if stock.has(id):
		health = stock[id].pop_back()
		if stock[id].is_empty():
			stock.erase(id)
	elif not yard.game.bag.exchange(yard.cost(id)):
		return false
	if id in BuildBook.DECKS:
		lift_player(id,point,turn)
	yard.construct(id,point,health,turn)
	commit(before,"Placed "+yard.specs[id].name)
	yard.feel.land(yard.placed[point])
	return true


func lift_player(id: String, point: Vector3, turn: float) -> void:
	var p: FPSController = yard.game.player
	var feet := [[p.position+Vector3.UP*.9,Vector3(.3,.9,.3),Vector2.RIGHT,Vector2.DOWN]]
	if BuildBook.meet(feet,BuildBook.boxes(id,point,turn)) and yard.step_up(id,point)>=0:
		p.position.y += yard.step_up(id,point)


# Move keeps the piece, its wounds and every wire that still reaches.
func move(from: Vector3, to: Vector3, turn: float) -> void:
	var before := record()
	var body: StaticBody3D = yard.placed[from]
	var id: String = body.get_meta("piece")
	var links: Dictionary = yard.grid.links.duplicate()
	var health := int(body.get_meta("hp"))
	var opened:=bool(body.get_meta("opened",false))
	yard.erase(from)
	if id in BuildBook.DECKS:
		lift_player(id,to,turn)
	yard.construct(id,to,health,turn,opened)
	for target in links:
		var a: Vector3 = to if links[target]==from else links[target]
		var b: Vector3 = to if target==from else target
		if not yard.grid.links.has(b):
			yard.grid.connect_wire(a,b)
	var fell := settle()
	commit(before,"Moved "+yard.specs[id].name)
	yard.feel.land(yard.placed[to],true)
	if fell:
		yard.game.notify("%d unsupported   ·   Kept in stock" % fell)


func store(point: Vector3) -> void:
	var before := record()
	var label: String = yard.specs[yard.placed[point].get_meta("piece")].name
	bank(point)
	var fell := settle()
	commit(before,"Stored "+label)
	yard.feel.lift()
	yard.game.notify("%s stored%s" % [label,"   ·   %d above it too" % fell if fell else ""])


# Half the price back, less for damage, never more than the bag holds.
func refund(point: Vector3) -> Dictionary:
	var body: StaticBody3D = yard.placed[point]
	var spec: Dictionary = yard.specs[body.get_meta("piece")]
	var back := {}
	for id in spec.cost:
		var amount := roundi(spec.cost[id]*.5*float(body.get_meta("hp"))/spec.max_hp)
		amount = mini(amount,yard.game.bag.limit(id)-yard.game.bag.count(id))
		if amount>0:
			back[id] = amount
	return back


func scrap(point: Vector3) -> void:
	var before := record()
	var label: String = yard.specs[yard.placed[point].get_meta("piece")].name
	yard.game.bag.exchange(refund(point))
	yard.erase(point)
	var fell := settle()
	commit(before,"Scrapped "+label)
	yard.feel.lift()
	yard.game.notify("%s scrapped%s" % [label,"   ·   %d above it kept in stock" % fell if fell else ""])


func repair_price(point: Vector3) -> Dictionary:
	var body: StaticBody3D = yard.placed[point]
	var spec: Dictionary = yard.specs[body.get_meta("piece")]
	var gone: float = 1-float(body.get_meta("hp"))/spec.max_hp
	var price := {}
	for id in spec.cost:
		if gone>0:
			price[id] = ceili(spec.cost[id]*.5*gone)
	return price


func repair(point: Vector3) -> bool:
	var price := repair_price(point)
	if price.is_empty():
		yard.feel.refuse("Nothing to repair")
		return false
	var before := record()
	if not yard.game.bag.exchange(InventoryState.payment(price)):
		yard.feel.refuse("Insufficient materials")
		return false
	var body: StaticBody3D = yard.placed[point]
	body.set_meta("hp",int(yard.specs[body.get_meta("piece")].max_hp))
	commit(before,"Repaired "+yard.specs[body.get_meta("piece")].name)
	yard.feel.land(body,true)
	return true


# Every damaged piece, worst first, for as long as the materials last. One undo takes it all back.
func mend() -> int:
	var hurt := []
	for point in yard.placed:
		var body: StaticBody3D = yard.placed[point]
		var share: float = float(body.get_meta("hp"))/yard.specs[body.get_meta("piece")].max_hp
		if share<1:
			hurt.append([share,point])
	if hurt.is_empty():
		yard.feel.refuse("Nothing to repair")
		return 0
	hurt.sort_custom(func(a,b): return a[0]<b[0])
	var before := record()
	var done := 0
	for row in hurt:
		if yard.game.bag.exchange(InventoryState.payment(repair_price(row[1]))):
			var body: StaticBody3D = yard.placed[row[1]]
			body.set_meta("hp",int(yard.specs[body.get_meta("piece")].max_hp))
			yard.feel.puff(body,Vector3.ZERO,BuildBook.SIZE[body.get_meta("piece")])
			done += 1
	if done==0:
		yard.feel.refuse("Insufficient materials")
		return 0
	commit(before,"Repaired %d" % done)
	yard.feel.lift()
	yard.game.notify("%d repaired%s" % [done,"   ·   %d need more materials" % (hurt.size()-done) if done<hurt.size() else ""])
	return done

