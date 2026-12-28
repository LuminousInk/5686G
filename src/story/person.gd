class_name Person
extends AnimatableBody3D

# Somebody with a name, a job and somewhere to be. Walks a short round between marks known to be clear,
# takes shelter in a raid, and says something in passing.
const Rig = preload("res://actors/humanoid.gd")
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
var busy := false
var hiding := false
var going := Vector3.INF
var trail := []
var clip := ""
var quiet := 0.0
var greeted := false
var life: AnimationPlayer
var stuck := 0.0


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
	if not Visuals.mount(figure,look):
		Visuals.mount(figure,{"mesh_path":"res://archive/characters/%s.gltf" % ("dealer" if String(row.id).hash()%2 else "ticket")})
	figure.scale = Vector3.ONE*float(look.get("scale",1.0))
	set_meta("eyes",float(look.get("eyes",1.5)))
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
		return
	var bounds := AABB()
	for mesh in box.find_children("*","MeshInstance3D",true,false):
		bounds = bounds.merge(mesh.get_aabb())
	box.scale = Vector3(.62,.44/maxf(bounds.size.y,.1),.62)
	box.top_level = true
	box.position = at
	set_meta("seat",box)


func settle() -> void:
	var row: Dictionary = spec.raid if hiding and spec.has("raid") else spec.spots[spot]
	figure.rotation.y = deg_to_rad(row.get("face",0))
	var pose: String = row.get("clip","idle")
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
	play(["talk","talk2","talk3"].pick_random() if speaking.to_lower().begins_with(String(spec.name).split(" ")[0].to_lower()) else "idle")


# Shelter, or the wall for those who fight.
func alarm(on: bool) -> void:
	if hiding==on or not spec.has("raid"):
		return
	hiding = on
	go(mark(spec.raid) if on else mark(spec.spots[spot]),spec.raid.get("via",[]) if on else [])


func go(to: Vector3, via := []) -> void:
	trail = via.map(func(p): return Vector3(p[0],0,p[1]))+[to]
	going = trail.pop_front()
	walking = true
	clip = ""
	play("run" if hiding else "walk")


func _physics_process(delta: float) -> void:
	var away: float = global_position.distance_to(game.player.global_position)
	visible = away<NEAR*2.4
	quiet = maxf(0,quiet-delta)
	if life:
		life.active = away<NEAR
	if busy or away>NEAR*1.6:
		return
	if walking:
		walk(delta,away)
		return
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
