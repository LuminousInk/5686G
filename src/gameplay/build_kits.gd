class_name BuildKits
extends RefCounted

# Ready-made plans. One placement puts up every piece, and from then on each is an ordinary piece.
# rows: [piece, offset, yaw]. wires: rows joined from the feed to the consumer. The open side faces the builder.
const PLANS := {
	"kit_shack":{"name":"Shack","note":"A furnished room with a door, windows and a roof",
		"rows":[["floor",Vector3(-1,0,-1),0],["floor",Vector3(1,0,-1),0],["floor",Vector3(-1,0,1),0],["floor",Vector3(1,0,1),0],
			["wall",Vector3(-1,.18,-2),180],["wall",Vector3(1,.18,-2),180],["wall",Vector3(-2,.18,-1),270],["wall_window",Vector3(-2,.18,1),270],
			["wall_window",Vector3(2,.18,-1),90],["wall",Vector3(2,.18,1),90],["doorway",Vector3(-1,.18,2),0],["wall_window",Vector3(1,.18,2),0],
			["gate_door",Vector3(-1.525,.2,2),0],["roof",Vector3(-1,2.78,-1),0],["roof",Vector3(1,2.78,-1),0],["roof",Vector3(-1,2.78,1),0],["roof",Vector3(1,2.78,1),0],
			["bed",Vector3(1.35,.18,-.88),0],["crate_box",Vector3(-1.35,.18,-1.5),0]]},
	"kit_tower":{"name":"Watchtower","note":"A lookout with stairs and cover on three sides",
		"rows":[["floor",Vector3(0,0,-2),0],["floor",Vector3(0,0,0),0],["floor",Vector3(0,0,2),0],
			["post",Vector3(-1,.18,-3),0],["post",Vector3(1,.18,-3),0],["post",Vector3(-1,.18,-1),0],["post",Vector3(1,.18,-1),0],
			["stairs",Vector3(0,.18,1),0],["floor",Vector3(0,2.78,-2),0],
			["half_wall",Vector3(0,2.96,-3),180],["half_wall",Vector3(-1,2.96,-2),270],["half_wall",Vector3(1,2.96,-2),90]]},
	"kit_nest":{"name":"Turret nest","note":"A turret behind cover, already wired to its generator",
		"rows":[["barricade",Vector3(-1,0,-1.4),0],["barricade",Vector3(0,0,-1.4),0],["barricade",Vector3(1,0,-1.4),0],
			["auto_turret",Vector3(0,0,-.2),0],["generator",Vector3(0,0,1.2),0]],"wires":[[4,3]]},
	"kit_wall":{"name":"Scrap wall","note":"Four panels in a row",
		"rows":[["corrugated_wall",Vector3(-1.5,0,0),0],["corrugated_wall",Vector3(-.5,0,0),0],["corrugated_wall",Vector3(.5,0,0),0],["corrugated_wall",Vector3(1.5,0,0),0]]},
	"kit_water":{"name":"Water point","note":"A pump and a lamp, already wired to a generator",
		"rows":[["water_pump",Vector3(0,0,0),0],["generator",Vector3(1.5,0,0),0],["light",Vector3(-1.2,0,0),0]],"wires":[[1,0],[1,2]]}}


static func has(id: String) -> bool:
	return PLANS.has(id)


# Every piece of a plan where it would stand: [piece, point, yaw].
static func rows(id: String, point: Vector3, turn: float) -> Array:
	var basis := Basis(Vector3.UP,deg_to_rad(turn))
	var list := []
	for row in PLANS[id].rows:
		list.append([row[0],BuildBook.tidy(point+basis*row[1]),BuildBook.angle(row[2]+turn)])
	return list


static func price(list: Array, specs: Dictionary) -> Dictionary:
	var total := {}
	for row in list:
		for key in specs[row[0]].cost:
			total[key] = int(total.get(key,0))+int(specs[row[0]].cost[key])
	return total


# The entry the build bar reads, worked out from the pieces so it never disagrees with them.
static func spec(id: String, specs: Dictionary) -> Dictionary:
	var sum := {"id":id,"name":PLANS[id].name,"category":"structure","note":PLANS[id].note,"mesh_path":"","cost":price(PLANS[id].rows,specs)}
	for key in ["max_hp","power_used","power_produced","defense_rating","water_per_day"]:
		sum[key] = 0
		for row in PLANS[id].rows:
			sum[key] += int(specs[row[0]][key])
	return sum


# Why the ground will not take this plan, or an empty string. The pieces hold each other up.
static func ground(yard, id: String, point: Vector3, turn: float) -> String:
	if yard.placed.size()+PLANS[id].rows.size()>BuildBook.LIMIT:
		return "Settlement is full"
	for row in rows(id,point,turn):
		var flat := Vector2(row[1].x,row[1].z).length()
		if flat>31 or flat<8.6:
			return "Outside build area"
		if row[1].distance_to(Vector3(26,0,0))<2:
			return "Breach reserved"
		if row[1].y<.02 and not yard.support.level(row[0],row[1],row[2]):
			return "Needs flat ground"
	return ""


# Put it all up at once. A wall that a neighbour already has there is shared, and not paid for.
static func put(yard, id: String, point: Vector3, turn: float) -> bool:
	var edit = yard.edit
	var before: Dictionary = edit.record()
	var list := rows(id,point,turn)
	var kept := list.filter(func(row): return row[0] not in BuildBook.WALLS or not yard.support.clash(row[0],row[1],row[2]))
	if not yard.game.bag.exchange(InventoryState.payment(price(kept,yard.specs))):
		return false
	var bodies := []
	for row in kept:
		yard.construct(row[0],row[1],int(yard.specs[row[0]].max_hp),row[2])
		bodies.append(yard.placed[row[1]])
	for wire in PLANS[id].get("wires",[]):
		yard.grid.connect_wire(list[wire[0]][1],list[wire[1]][1])
	edit.commit(before,"Placed "+PLANS[id].name)
	yard.feel.raise(bodies)
	return true
