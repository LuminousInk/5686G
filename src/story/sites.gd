class_name Sites
extends Node

# Fights and errands away from the yard. Each wakes when the player comes near and its quest wants it.
const CAMP := Vector3(-14,0,-1190)
const POLES := [[10,62],[34,78],[62,70],[70,40],[62,12],[30,50],[4,60]]
const ROACHES := [["roach_lot",Vector3(-51,0,-34),["radroach","radroach","radroach","radroach","radroach","radroach"]],["roach_road",Vector3(42,0,-43),["radroach","radroach","radroach","radroach"]]]
var game
var live := {}
var rounds := {}
var road


func _init(session) -> void:
	game = session
	name = "Sites"


# Whoever is out here, on the ground they stand on.
func rows(list: Array, middle: Vector3, wide: float) -> Array:
	var out := []
	for i in list.size():
		var turn := TAU*i/list.size()+.4
		var spot := middle+Vector3(cos(turn),0,sin(turn))*wide*(.55 if i%2 else 1.0)
		out.append({"enemy":list[i],"kind":list[i],"at":spot})
	return out


# Only this authored alley uses explicit exterior starting positions.
# Town lot_3 ends at x126.15 and lot_11 starts x128.85; the
# surveyed alley path is x127.5. Keep the exact four enemy kinds,
# original arena center/radius and triggering/clearing conditions.
func alley_rows() -> Array:
	return [
		{"enemy":"ghoul","kind":"ghoul","at":Vector3(127.7,0,95.5)},
		{"enemy":"ghoul","kind":"ghoul","at":Vector3(127.25,0,97.8)},
		{"enemy":"ghoul","kind":"ghoul","at":Vector3(127.65,0,100.1)},
		{"enemy":"ghoul_hardened","kind":"ghoul_hardened","at":Vector3(127.45,0,102.7)}
	]


func fight(id: String, list: Array, middle: Vector3, wide: float, won: Callable, authored: Array = []) -> void:
	if live.has(id):
		return
	var spawn_rows: Array = rows(list,middle,wide*.6) if authored.is_empty() else authored
	var arena = Skirmish.begin(game,spawn_rows,middle,wide)
	live[id] = arena
	arena.cleared.connect(func():
		live.erase(id)
		won.call())


func near(point: Vector3, wide: float) -> bool:
	var from: Vector3 = game.car.global_position if game.car.driving else game.player.global_position
	return Vector2(from.x-point.x,from.z-point.z).length()<wide


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames()%20 or game.hp<=0:
		return
	var story: Story = game.story
	if story.at("side_house_special","locker") and not story.has("locker_cleared") and near(Vector3(127,0,36),26):
		fight("locker",["skitter","skitter","skitter","skitter","skitter"],Vector3(127,0,37),9,func(): story.hear("locker_cleared"))
	if story.at("side_triage","fetch") and not story.has("alley_quiet") and near(Vector3(135,0,103),24):
		var won := func(): story.mark("alley_quiet")
		fight("alley",["ghoul","ghoul","ghoul","ghoul_hardened"],Vector3(135,0,100),9,won,alley_rows())
	if story.at("act1_ranch_scout","road") or story.at("act1_ranch_scout","camp"):
		north(story)
	# The car park behind Shed 9 and the works road have been left to the roaches.
	if story.has("raid_prologue") and not game.yard.defense.active and YardMoves.ready():
		for nest in ROACHES:
			if not story.has(nest[0]) and near(nest[1],30):
				fight(nest[0],nest[2],nest[1],13,func(): story.mark(nest[0]))
	# The gang walks home once nobody is watching them go.
	if story.has("gang_freed") and not story.has("convoy_home") and not near(CAMP,150):
		game.director.speak("Dale","camp_home")
		story.mark("convoy_home")


func north(story: Story) -> void:
	story.mark("camp_up")
	if not story.has("road_clear") and not live.has("road") and near(Vector3(-40,0,-500),130):
		game.director.speak("Jo","road_near")
		live["road"] = RoadFight.begin(game,[{"kind":"gunner","at":Vector3(-3,0,-30)},{"kind":"rammer","at":Vector3(3,0,-48)},{"kind":"marauder","at":Vector3(9,0,-20)}],Vector3(-38,0,-610))
		live["road"].lost.connect(func(): live.erase("road"))
		live["road"].cleared.connect(func():
			live.erase("road")
			story.mark("road_clear"))
	if story.at("act1_ranch_scout","road") and near(CAMP,150):
		story.fire("reached_milepost")
		game.director.speak("The Tallyman","camp_near")
	if story.at("act1_ranch_scout","camp") and not story.has("camp_quiet") and near(CAMP,95):
		fight("camp",guards(story),CAMP,26,func():
			story.mark("camp_quiet")
			game.director.speak("Ruth","camp_done"))


# How many are left to fight depends on what was said down the call box.
func guards(story: Story) -> Array:
	if story.has("camp_fooled"):
		return ["skitter","skitter","marauder"]
	if story.has("camp_split"):
		return ["skitter","skitter","skitter","marauder","gandy"]
	var all := ["skitter","skitter","skitter","marauder","stalker","gandy","gandy"]
	return all+["marauder"] if story.has("camp_warned") else all


func course() -> void:
	if live.has("loop"):
		return
	var run = RoadRun.begin(game,POLES.map(func(p): return Vector3(p[0],0,p[1])),90.0)
	live["loop"] = run
	run.done.connect(func(time: float):
		live.erase("loop")
		if time<55:
			game.story.mark("loop_record")
		game.notify("%.1f seconds" % time)
		game.story.fire("loop_done"))
	run.failed.connect(func():
		live.erase("loop")
		game.notify("Too slow   ·   Ask Pilar for another go"))


func clear() -> void:
	for id in live:
		if is_instance_valid(live[id]):
			live[id].end()
	live.clear()
