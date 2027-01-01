class_name Person
extends AnimatableBody3D

# Somebody with a name, a job and somewhere to be. Walks a short round between marks known to be clear,
# takes shelter in a raid, and says something in passing.
const JOB := preload("res://story/person_job.gd")
const OwnerPilar = preload("res://private_preview/owner_original_pilar.gd")
const OwnerVance = preload("res://private_preview/owner_original_vance.gd")
const Rig = preload("res://actors/humanoid.gd")
const PACE := 1.25
const HASTE := 3.4
const NEAR := 60.0
const NEAREST := {"hammer":["work"],"lean":["nervous","idle3"],"work":["fix"],"look":["idle2"],"cower":["nervous"],"aim":["idle"],"talk2":["talk"],"talk3":["talk"]}
var game
var spec := {}
var figure: Node3D
var spot := 0
var wait := 0.0
var walking := false
var busy := false
var hiding := false
var working := false
var hurry := false
var going := Vector3.INF
var trail := []
var clip := ""
var quiet := 0.0
var greeted := false
var life: AnimationPlayer
var stuck := 0.0
var reload := 0.0
var flash: Node3D
var authored_presentation: Node
var owner_original_pilar_pending := false
var owner_original_pilar_active := false
var owner_original_pilar_look: Dictionary = {}
var owner_original_vance_pending := false
var owner_original_vance_active := false
var owner_original_vance_look: Dictionary = {}
# Marks a job gives them, in place of their own, and which job that is.
var duty := []
var post_of := []
var inside := false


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
	owner_original_pilar_pending = OwnerPilar.requested(game,row)
	owner_original_vance_pending = OwnerVance.requested(game,row)
	if owner_original_pilar_pending:
		owner_original_pilar_look = look.duplicate(true)
	elif owner_original_vance_pending:
		owner_original_vance_look = look.duplicate(true)
	elif not Visuals.mount(figure,look):
		Visuals.mount(figure,{"mesh_path":"res://archive/characters/%s.gltf" % ("dealer" if String(row.id).hash()%2 else "ticket")})
	figure.scale = Vector3.ONE*float(look.get("scale",1.0))
	set_meta("eyes",float(look.get("eyes",1.5)))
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


# One exact selected original Day2 role; never global art replacement.
func prepare_existing_owner_original_pilar(look: Dictionary) -> bool:
	if not OwnerPilar.requested(game,spec) or owner_original_pilar_active or is_instance_valid(authored_presentation) or figure.get_child_count()!=0:return false
	owner_original_pilar_look=look.duplicate(true)
	owner_original_pilar_pending=true
	return true


func install_owner_original_pilar() -> bool:
	if not owner_original_pilar_pending or owner_original_pilar_active or not is_inside_tree():return false
	var model:=OwnerPilar.mount(game,spec,owner_original_pilar_look,figure)
	if model==null:return false
	var players:=model.find_children("*","AnimationPlayer",true,false)
	if players.size()!=1:
		model.free();return false
	life=players[0] as AnimationPlayer
	owner_original_pilar_pending=false
	owner_original_pilar_active=true
	set_meta("owner_original_pilar",true)
	settle()
	return true


func prepare_existing_owner_original_vance(look: Dictionary) -> bool:
	if not OwnerVance.requested(game,spec) or owner_original_vance_active or is_instance_valid(authored_presentation) or figure.get_child_count()!=0:return false
	owner_original_vance_look=look.duplicate(true)
	owner_original_vance_pending=true
	return true


func install_owner_original_vance() -> bool:
	if not owner_original_vance_pending or owner_original_vance_active or not is_inside_tree():return false
	var model:=OwnerVance.mount(game,spec,owner_original_vance_look,figure)
	if model==null:return false
	var players:=model.find_children("*","AnimationPlayer",true,false)
	if players.size()!=1:
		model.free();return false
	life=players[0] as AnimationPlayer
	owner_original_vance_pending=false
	owner_original_vance_active=true
	set_meta("owner_original_vance",true)
	settle()
	return true


# Optional source-bound visual, supplied only by a caller that has verified source and fit.
# The stock visual and role remain the default; this never creates an NPC or changes gameplay.
func install_authored_presentation(source: Node3D, bindings: Dictionary, offset: Vector3, scale_factor: float) -> bool:
	if is_instance_valid(authored_presentation) or not is_inside_tree():
		return false
	var adapter: Node = load("res://story/person_authored_presentation.gd").new()
	if not adapter.install(self,source,bindings,offset,scale_factor):
		adapter.free()
		return false
	authored_presentation = adapter
	# A verified source adapter owns the model pose; no second procedural arm modifier.
	Hammer.hold(self,false)
	return true


# The caller receives its source back; it may free or reuse it. Stock visibility is restored.
func clear_authored_presentation() -> Node3D:
	if not is_instance_valid(authored_presentation):
		return null
	var adapter := authored_presentation
	authored_presentation = null
	var source: Node3D = adapter.stop()
	remove_child(adapter)
	adapter.queue_free()
	if not walking and not hiding and not inside and JOB.home(self).get("clip","")=="hammer":
		Hammer.hold(self,true)
	return source


func rounds() -> Array:
	return duty if duty else spec.spots


# Take up a job's marks, or go back to their own. They walk there unless the yard has only just been loaded.
func employ(spots: Array, at_once := false) -> void:
	duty = spots
	spot = 0
	indoors(false)
	var goal := mark(rounds()[0])
	if at_once:
		position = Vector3(goal.x,position.y,goal.z)
		walking = false
		clip = ""
		ground.call_deferred()
		settle()
	else:
		go(goal,game.plots.crew.life.route(position,goal))


func indoors(on: bool) -> void:
	inside = on
	collision_layer = 0 if on else 1


func mark(row: Dictionary) -> Vector3:
	return Vector3(row.at[0],0,row.at[1])


# A crate to sit on, left where it stands.
func seat(at: Vector3) -> void:
	var box := Visuals.mount(self,{"mesh_path":"res://archive/prop/salvage_crate.gltf"})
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
	if spec.has("opening_raid") and game.director.label=="raid_640":
		return spec.opening_raid
	var asked: Dictionary = spec.get("stand",{})
	return asked if asked and game.story.has(asked["if"]) else spec.raid


func settle() -> void:
	var row: Dictionary = post() if hiding and spec.has("raid") else JOB.home(self)
	figure.rotation.y = deg_to_rad(row.get("face",0))
	var pose: String = row.get("clip","idle")
	Hammer.hold(self,pose=="hammer" and not is_instance_valid(authored_presentation))
	if pose=="inside":
		indoors(true)
		return
	if pose=="sit" and duty and not hiding:
		if not has_meta("seat"):
			seat(position)
		elif not walking:
			get_meta("seat").position = position
	play(["idle","idle2","idle3"][String(name).hash()%3] if pose=="idle" else pose)


# A named clip when this body has it, otherwise the nearest thing it can do.
func play(id: String, pace := 1.0) -> void:
	if not life:
		return
	if owner_original_pilar_active:
		# Exact source has idle/talk/walk only. Work/rest use the original idle;
		# an unsupported run uses original walk, never an invented run claim.
		var exact: String = "talk" if id.begins_with("talk") else ("walk" if id in ["walk","run"] else "idle")
		set_meta("owner_original_pilar_requested_pose",id)
		set_meta("owner_original_pilar_actual_pose",exact)
		if clip==exact and life.is_playing():return
		clip=exact
		var rate:float = float(life.get_meta("private_civilian_walk_rate",1.)) if exact=="walk" else 1.
		life.play(exact,.3,rate)
		return
	if owner_original_vance_active:
		# Exact source has idle/talk/walk only. Work/rest use the original idle;
		# an unsupported run uses original walk, never an invented run claim.
		var exact: String = "talk" if id.begins_with("talk") else ("walk" if id in ["walk","run"] else "idle")
		set_meta("owner_original_vance_requested_pose",id)
		set_meta("owner_original_vance_actual_pose",exact)
		if clip==exact and life.is_playing():return
		clip=exact
		var rate:float = float(life.get_meta("private_civilian_walk_rate",1.)) if exact=="walk" else 1.
		life.play(exact,.3,rate)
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
	life.play(pick,.3,pace)
	if id!="wave" and not walking:
		life.seek(randf()*row.length)


func ground() -> void:
	var from := Vector3(global_position.x,global_position.y+2.5,global_position.z)
	var hit: Dictionary = game.ray(from,from+Vector3.DOWN*7,[get_rid(),game.player.get_rid()])
	if hit:
		global_position.y = hit.position.y
		if has_meta("seat") and not walking:
			get_meta("seat").global_position.y = hit.position.y


func listen(on: bool) -> void:
	busy = on
	if on:
		walking = false
		play("talk")
	else:
		settle()


func gesture(speaking: String, _tags) -> void:
	# The exact classic dialogue book uses the literal speaker label Vance, not Doc.
	if owner_original_vance_active and speaking=="Vance":
		play("talk")
		return
	play(["talk","talk2","talk3"].pick_random() if speaking.to_lower().begins_with(String(spec.name).split(" ")[0].to_lower()) else "idle")


# Shelter, or the wall for those who fight.
func alarm(on: bool) -> void:
	if hiding==on or not spec.has("raid"):
		return
	hiding = on
	var worked := inside or not duty.is_empty()
	indoors(false)
	working = not on and JOB.due(self)
	hurry = working
	var goal := mark(post() if on else JOB.home(self))
	go(goal,JOB.way(self,goal) if working else game.plots.crew.life.route(position,goal) if worked else post().get("via",[]) if on else [])


func go(to: Vector3, via := []) -> void:
	trail = via.map(func(p): return Vector3(p[0],0,p[1]))+[to]
	going = trail.pop_front()
	Hammer.hold(self,false)
	walking = true
	clip = ""
	play("run" if hiding or hurry else "walk")


func _physics_process(delta: float) -> void:
	var away: float = global_position.distance_to(game.player.global_position)
	visible = away<NEAR*2.4 and not inside
	quiet = maxf(0,quiet-delta)
	if life:
		# Walkers remain visibly in motion throughout the existing movement
		# radius. Distant idle/indoors bodies and separate authored adapters
		# retain their original animation LOD.
		var travelling := walking and not busy and not inside and away<=NEAR*1.6 and not is_instance_valid(authored_presentation)
		life.active = away<NEAR or travelling
	if busy or away>NEAR*1.6:
		return
	if walking:
		walk(delta,away)
		return
	if hiding:
		preload("res://story/person_aim.gd").stand(self,delta)
	if hiding or inside or working or spec.get("stay",false):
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
		if rounds().size()>1 and away>2.6:
			spot = (spot+1)%rounds().size()
			var goal := mark(rounds()[spot])
			go(goal,game.plots.crew.life.route(position,goal) if duty else rounds()[spot].get("via",[]))


func walk(delta: float, away: float) -> void:
	var flat := Vector3(going.x-global_position.x,0,going.z-global_position.z)
	if flat.length()<.12:
		if trail:
			going = trail.pop_front()
			return
		walking = false
		clip = ""
		settle()
		return
	var way := flat.normalized()
	# Keep the ordinary no-walk-through-player rule for every existing role.
	var blocked := away<1.1 and way.dot(global_position.direction_to(game.player.global_position))>.3
	if hiding and spec.has("opening_raid") and game.director.label=="raid_640":
		# The exact baked first-bell route uses actual capsule clearance, even in the proximity cone.
		blocked = not preload("res://story/person_raid_detour.gd").step_clear(self,way*minf(HASTE*delta,flat.length()))
	if blocked:
		stuck += delta
		if stuck>.2 and clip!="idle":
			play("idle")
		# Somebody with work to get to steps round whoever is standing in the way.
		if duty and stuck>.9:
			stuck = .01
			trail.push_front(going)
			var side := signf(way.cross(global_position.direction_to(game.player.global_position)).y)
			going = global_position+way.rotated(Vector3.UP,-1.4*(side if side else 1.0))*1.5
		return
	if stuck>0:
		stuck = 0
		clip = ""
		play("run" if hiding or hurry else "walk")
	var pace := HASTE if hiding or hurry else PACE
	global_position += way*minf(pace*delta,flat.length())
	figure.rotation.y = lerp_angle(figure.rotation.y,atan2(way.x,way.z),1-exp(-delta*7))
	if Engine.get_physics_frames()%6==get_index()%6:
		ground()
