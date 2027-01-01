class_name TownLitter
extends Node3D

# What the wind and two centuries of scavengers left along Temple's streets:
# paper and cans in the gutters, broken brick and glass under boarded windows,
# worse down the alleys. Placed by rule from the town plan, the same every time.
# Nothing here blocks, and doorways and wheel lanes stay clear.
const CELL := 24.0
const DOOR := 1.1
# What each kind of ground collects, as shape, weight, colours.
const GUTTER := [["paper",5,["cfc4a8","b9ab8b","a59a80"]],["wad",3,["c9bda0","a89b7e"]],["can",4,["7a3f27","8c8272","5f5a50"]],["leaves",6,["6d5230","84683c","57452b"]],
	["bottle",2,["3f4a2c","5a3a1e","6f7a70"]],["rubble",4,["8a7a64","6e6253"]],["card",1,["9a7a50","85683f"]]]
const WALL := [["brick",3,["7c4530","6a3c2c","8b5a42"]],["half_brick",4,["7c4530","6a3c2c","8b5a42"]],["rubble",6,["9c8b74","7f705d","8b5a42"]],["leaves",3,["6d5230","57452b"]],
	["paper",2,["cfc4a8","a59a80"]],["splinter",3,["7d6444","5f4c35"]],["bottle",1,["3f4a2c","5a3a1e"]]]
const BROKEN := [["glass",6,["8fa39a","a9b8ad"]],["splinter",4,["7d6444","5f4c35"]],["plank",2,["7d6444","6a543a"]],["half_brick",2,["7c4530","8b5a42"]],["paper",1,["cfc4a8"]]]
const ALLEY := [["card",3,["9a7a50","85683f"]],["can",5,["7a3f27","8c8272"]],["bottle",4,["3f4a2c","5a3a1e","6f7a70"]],["half_brick",3,["7c4530","6a3c2c"]],["rubble",5,["8a7a64","6e6253"]],
	["plank",1,["7d6444"]],["wad",3,["c9bda0","a89b7e"]],["leaves",3,["6d5230","57452b"]]]
# Lumps are built a metre across; the rest are life size.
const SIZE := {"rubble":[.05,.15],"wad":[.07,.12]}
const TUMBLED := ["brick","half_brick"]
var town: Town
var dice := RandomNumberGenerator.new()
# Each row is [shape, pose, colour].
var rows := []
var keep_off := []
# Each lot as [world to its own corner, half its front, depth], in the flat.
var walls := []


static func few() -> bool:
	return Picture.simple() or int(GameSettings.value("quality"))==0


static func spread(owner_town: Town) -> void:
	var litter := TownLitter.new()
	litter.name = "Litter"
	owner_town.add_child(litter)
	litter.lay(owner_town,few())


func lay(owner_town: Town, sparse: bool) -> void:
	town = owner_town
	dice.seed = 1881
	clearings()
	for street in town.plan.streets:
		if not street.get("walk_only",false):
			gutters(street)
	for i in town.plan.lots.size():
		frontage(i)
	publish(sparse)


# Parked cars, lamps and freight keep their own footprint.
func clearings() -> void:
	for id in town.plan.props:
		var solid: Vector3 = Town.SOLID[id]
		for row in town.plan.props[id]:
			keep_off.append([Vector2(row[0],row[1]),maxf(solid.x,solid.z)+.1])
	for row in town.plan.freight:
		keep_off.append([Vector2(row[1],row[2]),3.3])
	for row in town.plan.lots:
		var design: Dictionary = town.plan.designs[row.design]
		walls.append([town.get_node(String(row.id)).transform.affine_inverse(),design.bays*town.plan.bay*.5+.17,design.deep*town.plan.bay+.17])


func gutters(street: Dictionary) -> void:
	var along := 1 if street.from[0]==street.to[0] else 0
	var low: float = minf(street.from[along],street.to[along])
	var high: float = maxf(street.from[along],street.to[along])
	for side in [-1.0,1.0]:
		var at := low
		while at<high:
			# Rubbish gathers in runs with bare kerb between them.
			var run := dice.randf_range(1.5,6.0)
			for n in int(run*dice.randf_range(4,7.5)):
				var out: float = side*(street.half-.07-absf(dice.randfn(0,.28)))
				var spot := at+dice.randf()*run
				var p := Vector2(street.from[0]+out,spot) if along==1 else Vector2(spot,street.from[1]+out)
				if spot<high and not crossing(p,street):
					drop(GUTTER,p)
			at += run+dice.randf_range(.5,4.5)


# A street that cuts across keeps its own carriageway clean.
func crossing(p: Vector2, street: Dictionary) -> bool:
	for other in town.plan.streets:
		if other!=street and town.streets.band(other,other.half+(other.walk if other.get("walk_only",false) else 0.0)).has_point(p):
			return true
	return false


func frontage(index: int) -> void:
	var row: Dictionary = town.plan.lots[index]
	var design: Dictionary = town.plan.designs[row.design]
	var pose: Transform3D = town.get_node(String(row.id)).transform
	var bay: float = town.plan.bay
	var half: float = design.bays*bay*.5
	var deep: float = design.deep*bay
	var boarded: Array = town.plan.boarded.filter(func(pair): return int(pair[0])==index).map(func(pair): return int(pair[1]))
	for k in int(design.bays):
		var middle := (k+.5)*bay-half
		var opening := String(design.front[0][k])
		var shut := k in boarded
		for n in dice.randi_range(14,24) if shut else dice.randi_range(3,9):
			var x := middle+dice.randf_range(-.5,.5)*bay
			if opening.begins_with("entry") or opening.begins_with("dock"):
				# People and carts still use these.
				if absf(x-middle)<(DOOR if not shut else .0):
					continue
			if opening=="+":
				continue
			var z := .24+absf(dice.randfn(0,.45 if shut else .22))
			drop(BROKEN if shut and dice.randf()<.7 else WALL,flat(pose*Vector3(x,0,z)))
	# Down both sides, where nobody looks.
	for side in [-1.0,1.0]:
		for n in int(deep*dice.randf_range(2,3.8)):
			drop(ALLEY,flat(pose*Vector3(side*(half+.3+absf(dice.randfn(0,.35))),0,-dice.randf()*deep)))


func flat(at: Vector3) -> Vector2:
	return Vector2(at.x,at.z)


func drop(kinds: Array, p: Vector2) -> void:
	var total := 0
	for kind in kinds:
		total += kind[1]
	var pick := dice.randi()%total
	var chosen: Array = kinds[0]
	for kind in kinds:
		if pick<kind[1]:
			chosen = kind
			break
		pick -= kind[1]
	var shape: String = chosen[0]
	# Every draw is taken before anything is refused, so one blocked spot never moves the rest.
	var turn := dice.randf()*TAU
	var tilt := dice.randfn(0,.09) if shape in TUMBLED else 0.0
	var size: float = dice.randf_range(SIZE[shape][0],SIZE[shape][1]) if SIZE.has(shape) else dice.randf_range(.88,1.12)
	var tone := Color(chosen[2][dice.randi()%chosen[2].size()]).darkened(dice.randf()*.22)
	if blocked(p):
		return
	var ground := town.streets
	var h := surface(p)
	var fall := Vector3(ground.height(p.x-.5,p.y)-ground.height(p.x+.5,p.y),1,ground.height(p.x,p.y-.5)-ground.height(p.x,p.y+.5)).normalized()
	var pose := Basis(Quaternion(Vector3.UP,fall))*Basis(Vector3.UP,turn)*Basis(Vector3.RIGHT,tilt)
	rows.append([shape,Transform3D(pose.scaled_local(Vector3.ONE*size),Vector3(p.x,h-.004,p.y)),tone])


func surface(p: Vector2) -> float:
	return town.streets.height(p.x,p.y)+town.lift([p.x,p.y])


func blocked(p: Vector2) -> bool:
	for row in keep_off:
		if p.distance_to(row[0])<row[1]:
			return true
	for row in walls:
		var local: Vector3 = row[0]*Vector3(p.x,0,p.y)
		if absf(local.x)<row[1] and local.z<.17 and local.z>-row[2]:
			return true
	return false


# Phones and the low setting show half the pieces, close by, with no shadow.
func publish(sparse: bool) -> void:
	var cells := {}
	for i in rows.size():
		if sparse and i%2:
			continue
		var at: Vector3 = rows[i][1].origin
		var key := Vector2i(floori(at.x/CELL),floori(at.z/CELL))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(rows[i])
	var kit := LitterKit.new()
	for key: Vector2i in cells:
		var middle := Vector3((key.x+.5)*CELL,cells[key][0][1].origin.y,(key.y+.5)*CELL)
		var view := MeshInstance3D.new()
		view.mesh = kit.merge(cells[key].map(func(row): return [row[0],Transform3D(row[1].basis,row[1].origin-middle),row[2]]))
		view.position = middle
		view.layers |= Visuals.BOUNCED
		view.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		view.visibility_range_end = 30.0 if sparse else 46.0
		view.visibility_range_end_margin = 3
		if sparse:
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(view)
