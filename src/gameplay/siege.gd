class_name Siege
extends RefCounted

# What a raid wants besides you: a way through the weak car in the south train, the generators, and the seal on the
# tanker in the shed. How it arrives is in arrival.gd.
const Legacy := preload("res://gameplay/yard_layout_legacy.gd")
# The wall section that was never coupled up properly: its row and car in content/buildings/plots.json.
const WEAK_PLOT := "South train, west"
const WEAK_UNIT := 2
# They hit the car near one end, so it swings on the other like a gate.
const HIT := Vector3(-4,0,0)
const HINGE := Vector3(7,0,0)
const WALL := 150
# Ticks one pair of hands needs to break the seal alone.
const SEAL := 1500
# Whoever is big enough to go first at the wall.
const RAM := "dragoon"
const TAKES := {"metal_scrap":6,"caps":25}
var host
var game
var wall := WALL
var open := false
var plot := -1
var frame := Transform3D.IDENTITY
var seal := SEAL
var lost := false
var told := {}


func _init(defense) -> void:
	host = defense
	game = host.game
	for i in game.plots.plan.plots.size():
		if game.plots.plan.plots[i].get("name","")==WEAK_PLOT:
			plot = i
			frame = PlotWall.frames(game.plots.plan.plots[i])[WEAK_UNIT]*Transform3D(Basis.IDENTITY,HIT)


# Where they stand to break the seal, beside the tanker.
static func tap(session) -> Vector3:
	return Vector3(-29.0,0,-11.26) if session.plots.plan.get("yard_layout")==Legacy.DRESSED else Legacy.TAP


# A better wall takes longer.
func begin() -> void:
	mend()
	wall = WALL*(1+int(game.plots.sites[plot].tier)) if plot>=0 else 0
	seal = SEAL
	lost = false
	told.clear()


func outside() -> Vector3:
	return frame*Vector3(0,0,-3.4)


func inside() -> Vector3:
	return frame*Vector3(0,0,3.2)


# Everybody in the group gets the errand; those with no errand come for the player.
func assign(enemy: CharacterBody3D, group: Dictionary) -> void:
	var job: String = group.get("job","")
	if job.is_empty() or job=="wall" and plot<0 or job=="tanker" and not game.fixtures.here.has("fev_tanker"):
		return
	enemy.set_meta("job",job)
	if job=="wall":
		var start: Vector3 = host.routes[2][0]
		enemy.set_meta("lane",2)
		var path: PackedVector3Array = enemy.get_meta("path").slice(0,2)
		path.append_array(host.route_between(start,outside()))
		enemy.set_meta("path",path)


# Owns the walk to the errand and the work. False hands the body back to the hunt.
func lead(enemy: CharacterBody3D) -> bool:
	var brain = enemy.get_node("Brain")
	var door := ShedDoor.of(game)
	if door and door.bars(enemy):
		door.beat(enemy,brain)
		return true
	# First through the gate, then to work. The wall crew never gets that far.
	if not enemy.has_meta("job") or enemy.has_meta("coming") and enemy.get_meta("job")!="wall":
		return false
	match enemy.get_meta("job"):
		"wall": return at_wall(enemy,brain)
		"power": return at_power(enemy,brain)
		"tanker": return at_tanker(enemy,brain)
		"plots": return at_plots(enemy,brain)
	return false


func at_wall(enemy: CharacterBody3D, brain) -> bool:
	if open:
		if not enemy.has_meta("through"):
			enemy.set_meta("through",true)
			enemy.set_meta("path",PackedVector3Array([enemy.position,outside(),inside()]))
			enemy.set_meta("next",1)
		if int(enemy.get_meta("next"))<3:
			brain.enter("rush")
			brain.legs.follow(brain.ploy.pace,0)
			return true
		enemy.remove_meta("job")
		return false
	var gap := enemy.position.distance_to(outside())
	# The one with the rail goes first and the rest give him room.
	var near: float = 1.0 if brain.spec.id==RAM or not rammers() else 5.0+brain.eyes.serial%3
	if gap>near and int(enemy.get_meta("next"))<enemy.get_meta("path").size():
		brain.enter("rush")
		brain.legs.follow(maxf(brain.ploy.pace,Arrival.pace(brain.spec)),0)
		return true
	brain.face(frame.origin)
	if near>1.0:
		brain.enter("patrol")
		return true
	brain.enter("attack")
	var beat := int(enemy.get_meta("beat",60))-1
	if beat==28:
		brain.swing()
	if beat<=0:
		beat = 92
		strike(34 if brain.spec.id==RAM else 6)
	enemy.set_meta("beat",beat)
	return true


func rammers() -> bool:
	return host.attackers.any(func(e): return is_instance_valid(e) and game.targets.has(e) and e.get_meta("enemy")==RAM and e.has_meta("job"))


func strike(force: int) -> void:
	wall -= force
	game.sounds.at("blast",frame.origin+Vector3.UP,2,.6)
	game.shake.blast(frame.origin,.5,45)
	host.arrival.puff(frame.origin,1.2)
	tell("wall","They are ramming the south train")
	if wall<=0 and not open:
		collapse()


func collapse() -> void:
	open = true
	game.notify("The south train is breached")
	game.sounds.at("blast",frame.origin+Vector3.UP,6,.45)
	game.shake.blast(frame.origin,.9,60)
	host.arrival.puff(frame.origin,2.4)
	var body: StaticBody3D = game.plots.bodies[plot]
	var here := body.transform.affine_inverse()*frame*Transform3D(Basis.IDENTITY,-HIT)
	for part in body.get_children():
		if not part is Node3D:
			continue
		var spot: Vector3 = here.affine_inverse()*part.position
		if absf(spot.x)>7.2 or absf(spot.z)>2.2:
			continue
		if part is CollisionShape3D:
			part.disabled = true
		else:
			# Shoved in and over, clear of the gap.
			var to: Transform3D = here*Transform3D(Basis.IDENTITY,HINGE)*Transform3D(Basis(Vector3.UP,.56),Vector3(0,-.12,0))*Transform3D(Basis.IDENTITY,-HINGE)*(here.affine_inverse()*part.transform)
			part.create_tween().tween_property(part,"transform",to,.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# After the raid the yard drags the car back.
func mend() -> void:
	var door := ShedDoor.of(game)
	if door:
		door.mend()
	if not open:
		return
	open = false
	game.plots.show_site(plot)


func at_power(enemy: CharacterBody3D, brain) -> bool:
	var best := 60.0
	var goal := Vector3.INF
	for point in game.yard.placed:
		if game.yard.placed[point].get_meta("piece")=="generator" and enemy.position.distance_to(point)<best:
			best = enemy.position.distance_to(point)
			goal = point
	if goal==Vector3.INF or busy(brain,7):
		if goal==Vector3.INF:
			enemy.remove_meta("job")
		return false
	tell("power","They want the generator")
	brain.enter("rush")
	brain.legs.go(goal,1.0,0,.9)
	return true


# Whatever has been raised on the plots, the nearest first.
func at_plots(enemy: CharacterBody3D, brain) -> bool:
	var best := 80.0
	var site := -1
	var goal := Vector3.INF
	for i in game.plots.sites.size():
		if not game.plots.sites[i].building or game.plots.plan.plots[i].size=="wall":
			continue
		if game.plots.has_method("condition") and game.plots.condition(i)<=0:
			continue
		var at: Vector3 = game.plots.place(i).origin
		if enemy.position.distance_to(at)<best:
			best = enemy.position.distance_to(at)
			site = i
			goal = at
	if site<0 or not game.plots.has_method("strike"):
		enemy.remove_meta("job")
		return false
	if busy(brain,6):
		return false
	var size: Vector3 = PlotBuild.size_of(game.plots.plan.plots[site])
	if best>maxf(size.x,size.z)*.5+1.6:
		brain.enter("rush")
		if not brain.legs.go(goal,1.0,0,maxf(size.x,size.z)*.5+1.4):
			return true
	tell("plots","They are pulling the buildings down")
	brain.enter("attack")
	brain.face(goal)
	var beat := int(enemy.get_meta("beat",60))-1
	if beat==26:
		brain.swing()
	if beat<=0:
		beat = 90
		game.plots.strike(site,int(brain.spec.game_damage)*2)
		game.sounds.at("steel",enemy.position+Vector3.UP,3,.6)
		game.shake.blast(enemy.position,.3,20)
	enemy.set_meta("beat",beat)
	return true


# Close enough to be worth stopping for.
func busy(brain, near: float) -> bool:
	return brain.eyes.sees and brain.actor.position.distance_to(brain.eyes.spot())<near


func at_tanker(enemy: CharacterBody3D, brain) -> bool:
	if lost or not game.fixtures.here.has("fev_tanker"):
		enemy.remove_meta("job")
		return false
	if busy(brain,6):
		return false
	var spot := tap(game)+Vector3(.2*(brain.eyes.serial%2),0,brain.eyes.serial%3-1)*1.3
	if enemy.position.distance_to(spot)>1.8:
		brain.enter("rush")
		brain.legs.go(spot,1.0,.2,1.2)
		return true
	tell("tanker","They are at the tanker")
	brain.enter("attack")
	brain.face(game.fixtures.here.fev_tanker.global_position)
	var beat := int(enemy.get_meta("beat",50))-1
	if beat==20:
		brain.swing()
	if beat<=0:
		beat = 62
		game.sounds.at("steel",enemy.position+Vector3.UP*1.3,3,.7)
	enemy.set_meta("beat",beat)
	var before := seal
	seal -= 1
	for part in [.75,.5,.25]:
		if before>SEAL*part and seal<=SEAL*part:
			game.notify("Tanker seal   ·   %d%%" % roundi(part*100))
	if seal<=0:
		tapped()
	return true


# They fill what they can carry. It costs the yard, and the rest of them fight like it.
func tapped() -> void:
	lost = true
	var took := {}
	for key in TAKES:
		var held: int = game.bag.count(key)
		if held>0:
			took[key] = -mini(held,TAKES[key])
	if took:
		game.bag.exchange(took)
	var fed := ShedDoor.drink(game,host.attackers,tap(game))
	game.notify("The seal is broken   ·   They took a drum, and helped themselves" if fed==0 else "The seal is broken   ·   %d of them drank it" % fed)
	for enemy in host.attackers:
		if is_instance_valid(enemy) and game.targets.has(enemy):
			enemy.get_node("Brain").ploy.cheer(900)


func tell(id: String, text: String) -> void:
	if not told.has(id):
		told[id] = true
		game.notify(text)
