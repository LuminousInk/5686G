class_name Opening
extends Node

# The first quarter hour: one thing to do next, one thing to learn at a time, and what the yard looks like for it.
# Every lesson waits for the moment it is needed and goes once it has been done. Nothing here blocks the player.
const GUN_SPOTS := [[2.6,24.4],[-2.6,24.4],[3.4,25.6],[-3.4,22.6],[2.6,22.4]]
const POWER_SPOTS := [[7.0,20.2],[-6.4,22.4],[6.2,21.2],[-5.2,19.4],[5.6,24.6]]
const TOLD_FOR := 9.0
# Randy found one short belt: enough to show what a gate gun does, not enough to win the night for you.
const BELT := 7
const DRY := 1 << 20
var game
var from := Vector3.INF
var walked := 0.0
var fired := false
var reloaded := false
var held := 0
var gun_shots := 0
var spent := 0
var met := false


func _init(session) -> void:
	game = session
	name = "Opening"


func _ready() -> void:
	game.story.fired.connect(heard)


func heard(event: String) -> void:
	if event=="quest:randy_reactivate":
		bring_gun.call_deferred()


# Early enough in the act for any of this to matter.
func early() -> bool:
	return game.director.acting and game.story.quests["act1_timetable"].stage in ["wake","meet","pilot","build","first_bell"]


# Randy sets the gate gun and a generator out by the front corridor, and leaves the wire to somebody with thumbs.
func bring_gun() -> void:
	if not game.story.quests["act1_timetable"].stage in ["pilot","build","first_bell"] or game.story.has("gate_gun_out") or game.yard.defense.active:
		return
	var gun := clear_spot("auto_turret",GUN_SPOTS)
	var power := clear_spot("generator",POWER_SPOTS)
	if not gun.is_finite() or not power.is_finite():
		return
	game.yard.construct("auto_turret",gun,int(game.yard.specs.auto_turret.max_hp),180)
	game.yard.construct("generator",power,int(game.yard.specs.generator.max_hp),0)
	# Undo must not take back what the player never placed.
	game.yard.edit.history.clear()
	game.story.mark("gate_gun_out")
	game.director.speak("Randy","gate_gun_out")


func clear_spot(id: String, spots: Array) -> Vector3:
	for row in spots:
		var at := BuildBook.tidy(Vector3(row[0],0,row[1]))
		if game.yard.site(id,at,true).is_empty() and wire_accessible(id,at):
			return at
	return Vector3.INF


# Randy's new pieces need more than a non-intersecting construction box.
# A box entirely enclosed by the baked concave container surface can pass
# the existing site test yet be impossible to see or use from outside.
# Keep the original candidate order and require one actual reachable stand.
func wire_accessible(id: String, at: Vector3) -> bool:
	var nav: RID = game.get_world_3d().navigation_map
	if not nav.is_valid() or NavigationServer3D.map_get_iteration_id(nav)==0:
		return false
	var player: FPSController = game.player
	var origin: Vector3 = player.global_position
	var eye_offset: Vector3 = player.camera.global_position-origin
	var points: Array[Vector3] = [at+Vector3.UP*.8]
	for part in BuildBook.parts(id):
		# Both authored pieces have a centered box, unchanged by their yaw.
		var center: Vector3 = part[0]
		var size: Vector3 = part[1]
		points.append(at+center)
		points.append(at+center+Vector3.UP*size.y*.24)
	var capsule := CapsuleShape3D.new()
	capsule.radius = player.capsule.radius+.015
	capsule.height = player.capsule.height-.12
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = player.collision_mask
	query.exclude = [player.get_rid()]
	var lift := Vector3.UP*(float(player.collider.position.y)+.06)
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for radius in [1.35,1.8,2.2,2.5]:
		for i in 12:
			var side := Vector2.RIGHT.rotated(float(i)*PI/6.)
			var stand := at+Vector3(side.x*float(radius),0.,side.y*float(radius))
			var path: PackedVector3Array = NavigationServer3D.map_get_path(nav,origin,stand,true,2)
			# If Randy is ready while the player is already at this stand,
			# a one-point path is also a legitimate reachable endpoint.
			if path.is_empty() or Vector2(path[0].x-origin.x,path[0].z-origin.z).length()>1.2:
				continue
			var finish: Vector3 = path[-1]
			if path.size()==1 and Vector2(finish.x-origin.x,finish.z-origin.z).length()>.35:
				continue
			if Vector2(finish.x-stand.x,finish.z-stand.z).length()>.35:
				continue
			# Navigation polygons can sit above the actual walkable floor.
			# Use the real support ray for the physical capsule and camera.
			var floor_hit: Dictionary = game.ray(finish+Vector3.UP*.75,finish-Vector3.UP*1.25,[player.get_rid()])
			if floor_hit.is_empty():
				continue
			var surface: Vector3 = floor_hit.position
			var normal: Vector3 = floor_hit.normal
			if absf(surface.y-finish.y)>.8 or normal.y<.85:
				continue
			var foot := surface+Vector3.UP*.003
			query.transform = Transform3D(Basis.IDENTITY,foot+lift)
			if not space.intersect_shape(query,1).is_empty():
				continue
			var eye := foot+eye_offset
			for target in points:
				if eye.distance_to(target)>3.30:
					continue
				# The piece has not been constructed yet: its prospective
				# visible collision point must be unobstructed in the world.
				if game.ray(eye,target,[player.get_rid()]).is_empty():
					return true
	return false


func piece(id: String) -> StaticBody3D:
	for body: StaticBody3D in game.yard.placed.values():
		if body.get_meta("piece")==id and not (id=="auto_turret" and body.get_meta("powered",false)):
			return body
	return null


# The gate gun is standing there dead and something nearby could feed it.
func wiring() -> bool:
	return early() and game.story.has("gate_gun_out") and not game.story.has("gate_gun_live") and piece("auto_turret")!=null and piece("generator")!=null


# What E does to the end of the wire in view, or nothing.
func wire_hint(body) -> String:
	if not body is StaticBody3D or not wiring() or game.yard.defense.active:
		return ""
	var holding: bool = game.yard.grid.selected!=Vector3.INF
	match body.get_meta("piece",""):
		"generator": return "" if holding else "Take the wire"
		"auto_turret": return "Wire up the gate gun" if holding and not body.get_meta("powered",false) else ""
	return ""


# The one thing to do next, where the quest's own words are too wide for it.
func task(now: Dictionary) -> Dictionary:
	if not early() or now.get("quest","")!="act1_timetable":
		return now
	match now.stage:
		"wake":
			if game.yard.defense.active:
				now.objective = "Stop the ghouls at the front gate."
		"first_bell":
			# Raiders duck and fall back. Once met, the fight is here until the raid ends.
			met = game.yard.defense.active and (met or in_sight())
			if game.yard.defense.active:
				now.objective = "Hold the yard." if met else "Get to the front gate. They are coming up the road."
				now.at = []
			elif wiring():
				var holding: bool = game.yard.grid.selected!=Vector3.INF
				now.objective = "Run the wire to the gate gun." if holding else "Take the wire from Randy's generator by the front gate."
				now.at = ["gate_gun" if holding else "gate_power"]
	return now


func in_sight() -> bool:
	return game.yard.defense.attackers.any(func(body): return is_instance_valid(body) and body.visible and body.global_position.distance_to(game.player.global_position)<48)


func locate(id: String):
	var body := piece({"gate_gun":"auto_turret","gate_power":"generator"}.get(id,""))
	return body.global_position+Vector3.UP*.8 if body else null


# The one control worth naming right now.
func lesson() -> String:
	if not early() or game.modal or game.car.driving or game.yard.selected>=0 or game.hp<=0 or Front.touch:
		return ""
	if game.yard.defense.active:
		if game.rounds==0 and game.bag.count(game.weapon.ammo_id)>0 and not reloaded:
			return "R) Reload"
		if not fired:
			return "Left click) Fire    Right click) Aim"
		return ""
	if game.story.at("act1_timetable","wake"):
		return "" if walked>3 else "W A S D) Move    Mouse) Look    Shift) Run"
	return ""


func _physics_process(_delta: float) -> void:
	if not early():
		return
	var here: Vector3 = game.player.global_position
	if from.is_finite():
		walked += minf(here.distance_to(from),.5)
	from = here
	# Randy may be up before the act is ready for his gun, or find every spot taken. He keeps trying.
	if game.story.has("randy_online") and not game.story.has("gate_gun_out") and Engine.get_physics_frames()%60==0:
		bring_gun()
	if game.rounds<held:
		fired = true
	elif game.rounds>held and held>=0 and fired:
		reloaded = true
	held = game.rounds
	if game.story.has("gate_gun_out") and not game.story.has("gate_gun_live"):
		for body: StaticBody3D in game.yard.placed.values():
			if body.get_meta("piece")=="auto_turret" and body.get_meta("powered",false):
				game.story.mark("gate_gun_live")
				game.director.speak("Deacon","gate_gun_live")
				break
	# The first time it earns its keep, somebody notices.
	if game.yard.defense.active and game.yard.defense.shots>gun_shots and game.director.label=="raid_640" and game.story.mark("gate_gun_fired"):
		game.director.speak("Deacon","gate_gun_fired")
	var first_night: bool = game.yard.defense.active and game.director.label=="raid_640"
	if first_night and spent<BELT:
		spent += maxi(0,game.yard.defense.shots-gun_shots)
		if spent>=BELT:
			hold_fire(DRY)
			game.director.speak("Deacon","gate_gun_dry")
	elif not first_night and spent>0:
		spent = 0
		hold_fire(0)
	gun_shots = game.yard.defense.shots


# The gun still turns to follow them when it has nothing left to say.
func hold_fire(ticks: int) -> void:
	for body: StaticBody3D in game.yard.placed.values():
		if body.get_meta("piece")=="auto_turret":
			body.set_meta("cooldown",ticks)


# What the power decision bought, on the first night it matters.
func aftermath() -> void:
	var story = game.story
	spent = 0
	hold_fire(0)
	if story.has("clinic_priority_promised") or story.has("both_promised"):
		game.hp = game.progress.max_hp()
	game.director.speak("Vance","raid_640_choice",.8)
