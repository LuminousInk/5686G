class_name Person
extends AnimatableBody3D

# Somebody with a name, a job and somewhere to be. Walks a short round between marks known to be clear,
# takes shelter in a raid, and says something in passing.
const Rig = preload("res://actors/humanoid.gd")
const Company = preload("res://afterstorm/cast/company.gd")
const GiveWay = preload("res://story/give_way.gd")
const PACE := 1.25
const HASTE := 3.4
const NEAR := 60.0
const NEAREST := {"lean":["nervous","idle3"],"work":["fix"],"look":["idle2"],"cower":["nervous"],"aim":["idle"],"talk2":["talk"],"talk3":["talk"]}
var game
var spec := {}
var figure: Node3D
var spot := 0
var wait := 0.0
var walking := false
var plan := -1
var planned := Vector3.INF
var legs := PackedVector3Array()
var busy := false
var hiding := false
var going := Vector3.INF
var trail := []
var clip := ""
var quiet := 0.0
var greeted := false
var life: AnimationPlayer
var evasion: GiveWay
var stuck := 0.0
var reload := 0.0
var flash: Node3D
var watcher: CharacterBody3D


func setup(session, row: Dictionary, look: Dictionary) -> void:
	game = session
	spec = row
	name = String(row.id).to_pascal_case()
	set_meta("person",row.id)
	sync_to_physics = false
	collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = .3
	shape.shape.height = 1.75
	shape.position.y = .9
	add_child(shape)
	figure = Visuals.pivot(self,"VisualRoot")
	if row.has("mesh_path"):
		look = {"mesh_path":row.mesh_path,"scale":row.get("model_scale",1.0),"eyes":row.get("eyes",1.5)}
	if not Visuals.mount(figure,look) and not Company.mount(figure,row.look):
		Visuals.mount(figure,{"mesh_path":"res://archive/characters/%s.gltf" % ("dealer" if String(row.id).hash()%2 else "ticket")})
	figure.scale = Vector3.ONE*float(look.get("scale",1.0))
	set_meta("eyes",float(figure.get_meta("eye_level",look.get("eyes",1.5)))*figure.scale.y)
	if row.id=="conductor":
		Stance.lamp(figure,true)
	var players := figure.find_children("*","AnimationPlayer",true,false)
	if players:
		life = players[0]
	position = mark(row.spots[0])
	for place in row.spots:
		if place.get("clip","")=="sit" and not place.get("seated",false):
			seat(mark(place))
	settle()
	wait = randf_range(3,9)


func mark(row: Dictionary) -> Vector3:
	return Vector3(row.at[0],0,row.at[1])


# A crate to sit on, left where it stands.
func seat(at: Vector3) -> void:
	var box := Visuals.mount(self,{"mesh_path":"res://archive/prop/salvage_crate.gltf"})
	if not box:
		box = Visuals.mount(self,{"mesh_path":"res://afterstorm/cast/provisions.glb"})
	if not box:
		return
	var bounds := AABB()
	for mesh in box.find_children("*","MeshInstance3D",true,false):
		bounds = bounds.merge(mesh.get_aabb())
	box.scale = Vector3(.62,.44/maxf(bounds.size.y,.1),.62)
	box.top_level = true
	box.position = at
	set_meta("seat",box)


# Where they go in a raid. Being asked to stand can change it.
func post() -> Dictionary:
	var asked: Dictionary = spec.get("stand",{})
	return asked if asked and game.story.has(asked["if"]) else spec.raid


func settle() -> void:
	var row: Dictionary = post() if hiding and spec.has("raid") else spec.spots[spot]
	figure.rotation.y = deg_to_rad(row.get("face",0))
	var pose: String = row.get("clip","idle")
	if pose=="aim":
		Company.equip(figure)
	elif figure.has_meta("rifle"):
		figure.get_meta("rifle").hide()
	play(["idle","idle2","idle3"][String(name).hash()%3] if pose=="idle" else pose)


# A named clip when this body has it, otherwise the nearest thing it can do.
func play(id: String, pace := 1.0) -> void:
	if not life:
		return
	var pick := ""
	for name_of in [id]+NEAREST.get(id,[]):
		if life.has_animation(name_of+"-loop"):
			pick = name_of+"-loop"
		elif life.has_animation(name_of):
			pick = name_of
		if pick:
			break
	if pick.is_empty():
		if clip!=id:
			clip = id
			Rig.animate(figure,"run" if walking else "idle",false,.5 if walking else 1.0)
		return
	if clip==pick and life.is_playing():
		return
	clip = pick
	var row := life.get_animation(pick)
	row.loop_mode = Animation.LOOP_NONE if id=="wave" else Animation.LOOP_LINEAR
	if id in ["walk","run"]:
		pace *= Company.pace(life,id,PACE if id=="walk" else HASTE)
	life.play(pick,.3,pace)
	if id!="wave" and not walking:
		var start: float = figure.get_meta("offset") if figure.has_meta("offset") else randf()
		life.seek(start*row.length)


func ground() -> void:
	# A passing actor or the roof of a prop cannot become the next foot plant.
	var from := global_position+Vector3.UP*.51
	var hit: Dictionary = game.ray(from,from+Vector3.DOWN*7,[get_rid(),game.player.get_rid()])
	if hit and hit.normal.y>.7 and hit.collider is StaticBody3D and not hit.collider is AnimatableBody3D:
		global_position.y = hit.position.y
		if has_meta("seat") and not walking:
			get_meta("seat").global_position.y = hit.position.y


func listen(on: bool) -> void:
	busy = on
	if on:
		walking = false
		if figure.has_meta("rifle"):
			figure.get_meta("rifle").hide()
		play("talk")
	else:
		settle()


func gesture(speaking: String, _tags) -> void:
	play(["talk","talk2","talk3"].pick_random() if speaking.to_lower().begins_with(String(spec.name).split(" ")[0].to_lower()) else "idle")


# Shelter, or the wall for those who fight.
func alarm(on: bool) -> void:
	if hiding==on or not spec.has("raid"):
		return
	hiding = on
	go(mark(post()) if on else mark(spec.spots[spot]),post().get("via",[]) if on else [])


func go(to: Vector3, via := []) -> void:
	if figure.has_meta("rifle"):
		figure.get_meta("rifle").hide()
	trail = via.map(func(p): return Vector3(p[0],0,p[1]))+[to]
	plan = -1
	going = trail.pop_front()
	walking = true
	clip = ""
	play("run" if hiding else "walk")


func dodge(side: Vector3, across: float) -> void:
	if evasion and not evasion.turn_back:
		evasion.wait = maxf(evasion.wait,1.6)
		return
	var route := GiveWay.new()
	if route.plan(self,side,across):
		if evasion:
			route.origin = evasion.origin
		evasion = route


func _physics_process(delta: float) -> void:
	var away: float = global_position.distance_to(game.player.global_position)
	visible = away<NEAR*2.4
	quiet = maxf(0,quiet-delta)
	if life:
		life.active = away<NEAR
	if busy or away>NEAR*1.6:
		return
	if evasion:
		if evasion.advance(self,delta):
			return
		evasion = null
	if walking:
		walk(delta,away)
		return
	if clip=="wave" and life and not life.is_playing():
		settle()
	if hiding:
		stand(delta)
	if hiding or spec.get("stay",false):
		return
	if away<5 and not greeted and quiet<=0:
		greeted = true
		quiet = 40
		game.people.greet(self)
	elif away>14:
		greeted = false
	wait -= delta
	if wait<=0:
		wait = randf_range(14,38)
		if spec.spots.size()>1 and away>2.6:
			var from := spot
			spot = (spot+1)%spec.spots.size()
			go(mark(spec.spots[spot]),spec.spots[spot].get("via",[]) if spot==(from+1)%spec.spots.size() else [])


func walk(delta: float, away: float) -> void:
	var aim: Vector3 = game.yard.paths.follow(self,delta)
	if not aim.is_finite():
		return
	var flat := Vector3(aim.x-global_position.x,0,aim.z-global_position.z)
	if flat.length()<.12 and legs.size()==1:
		if trail:
			going = trail.pop_front()
			return
		walking = false
		clip = ""
		settle()
		return
	var way := flat.normalized()
	# Do not walk through the player.
	if away<1.1 and way.dot(global_position.direction_to(game.player.global_position))>.3:
		stuck += delta
		if stuck>.2 and clip!="idle":
			play("idle")
		return
	if stuck>0:
		stuck = 0
		clip = ""
		play("run" if hiding else "walk")
	var pace := HASTE if hiding else PACE
	global_position += way*minf(pace*delta,flat.length())
	figure.rotation.y = lerp_angle(figure.rotation.y,atan2(way.x,way.z),1-exp(-delta*7))
	if Engine.get_physics_frames()%6==get_index()%6:
		ground()


# The ones with rifles pick a target they can see, take their time, and do not always hit.
func stand(delta: float) -> void:
	if post().get("clip","")!="aim" or not game.people.armed:
		return
	reload -= delta
	if flash and reload<float(get_meta("beat",1.6))-.07:
		flash.hide()
	if has_meta("rifle_pose") and is_instance_valid(watcher) and game.targets.has(watcher):
		get_meta("rifle_pose").sight(Creatures.middle(watcher))
	if reload>0:
		return
	reload = randf_range(1.3,2.1)
	set_meta("beat",reload)
	var eye := global_position+Vector3.UP*1.5
	var best := 34.0
	var goal: CharacterBody3D
	for enemy in game.yard.defense.attackers:
		if not is_instance_valid(enemy) or not game.targets.has(enemy) or not enemy.visible:
			continue
		var chest := Creatures.middle(enemy)
		var away := eye.distance_to(chest)
		if away<best and game.ray(eye,chest,[get_rid(),game.player.get_rid()]).get("collider")==enemy:
			best = away
			goal = enemy
	if not goal:
		watcher = null
		return
	figure.rotation.y = atan2(goal.global_position.x-eye.x,goal.global_position.z-eye.z)
	if has_meta("rifle_pose"):
		watcher = goal
		get_meta("rifle_pose").sight(Creatures.middle(goal))
		get_meta("rifle_pose").kick(false)
	if not flash:
		flash = Rig.barrel_flash()
		Company.flash(figure,flash)
	flash.show()
	game.audio.spatial("combat.enemy_shot",eye)
	if randf()<.65:
		game.people.hits += 1
		game.hurt(goal,7)
