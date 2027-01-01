class_name StormAir
extends Node3D

# What the wind carries: ravens ahead of it, ground dust, grit past the eyes, tumbleweeds, and roofing that has had enough.
const RAVEN := "res://archive/storm/raven.glb"
const Landing := preload("res://weather/storm_tin_landing.gd")
const DOWN := Vector3(Weather.HEADING.x,0,Weather.HEADING.y)
var storm
var game
var cheap := false
var grit := GPUParticles3D.new()
var skim := GPUParticles3D.new()
var weeds := MultiMeshInstance3D.new()
var rolling := []
var tins := []
var birds := []
var dice := RandomNumberGenerator.new()


func _init(owner) -> void:
	storm = owner
	game = storm.game


func _ready() -> void:
	dice.randomize()
	cheap = initial_low_budget(game)
	blow(grit,160 if cheap else 620,Vector3(9,3.4,9),.55,Vector2(17,30))
	var line := QuadMesh.new()
	line.size = Vector2(.012,.42)
	line.material = StormKit.dust_paint(.42,null,false)
	grit.draw_pass_1 = line
	grit.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	blow(skim,26 if cheap else 90,Vector3(26,.2,26),2.2,Vector2(9,17))
	var cloud := QuadMesh.new()
	cloud.size = Vector2(3.4,1.5)
	cloud.material = StormKit.dust_paint(.17,StormKit.puff(),true)
	skim.draw_pass_1 = cloud
	var swell := CurveTexture.new()
	swell.curve = Curve.new()
	swell.curve.add_point(Vector2(0,.3))
	swell.curve.add_point(Vector2(1,1))
	skim.process_material.scale_curve = swell
	raise_weeds()
	loosen_tin()


# Front can automatically lower its live rendering budget independently
# of the saved options table. Match the active exterior quality at the
# instant this storm creates its authored particle/mesh populations.
static func initial_low_budget(session) -> bool:
	var level: int = session.front.level if is_instance_valid(session.front) else int(GameSettings.value("quality"))
	return level<1


func blow(node: GPUParticles3D, count: int, box: Vector3, life: float, speed: Vector2) -> void:
	node.amount = count
	node.lifetime = life
	node.local_coords = false
	node.emitting = false
	node.visibility_aabb = AABB(Vector3(-60,-10,-60),Vector3(120,40,120))
	var push := ParticleProcessMaterial.new()
	push.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	push.emission_box_extents = box
	push.direction = DOWN+Vector3.UP*.02
	push.spread = 5
	push.initial_velocity_min = speed.x
	push.initial_velocity_max = speed.y
	push.gravity = Vector3.ZERO
	push.scale_min = .5
	push.scale_max = 1.3
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0,.2,.75,1])
	fade.gradient.colors = PackedColorArray([Color(1,1,1,0),Color.WHITE,Color.WHITE,Color(1,1,1,0)])
	push.color_ramp = fade
	node.process_material = push
	add_child(node)


func raise_weeds() -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = StormKit.weed()
	many.instance_count = 4 if cheap else 9
	weeds.multimesh = many
	weeds.layers |= Visuals.BOUNCED
	weeds.custom_aabb = AABB(Vector3(-90,-2,-90),Vector3(180,12,180))
	add_child(weeds)
	for i in many.instance_count:
		rolling.append({"at":start_line(),"spin":Basis(),"size":dice.randf_range(.24,.46),"pace":dice.randf_range(.75,1.2),"beat":dice.randf()*TAU,"wait":i*3.1-24.0,"side":0.0})
		many.set_instance_transform(i,Transform3D(Basis().scaled(Vector3.ONE*.001),Vector3.DOWN*9))


func start_line() -> Vector3:
	return DOWN*-56+DOWN.cross(Vector3.UP)*dice.randf_range(-26,26)


# Sheets somebody laid on the stacks and meant to come back to. High up, so nobody sees them put there.
func loosen_tin() -> void:
	var mesh := StormKit.sheet()
	var stacks: Array = game.cover_stacks.filter(func(row): return Vector2(row[0],row[1]).length()<36)
	stacks.shuffle()
	for i in mini(4,stacks.size()):
		var row: Array = stacks[i]
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.layers |= Visuals.BOUNCED
		node.position = Vector3(row[0],int(row[3])*2.58+.06,row[1])
		node.rotation.y = dice.randf()*TAU
		add_child(node)
		tins.append({"node":node,"go":dice.randf_range(-7,16),"seat":node.transform,"speed":Vector3.ZERO,"loose":false,"down":false,"turn":Vector3(dice.randfn(),dice.randfn()*.4,dice.randfn()).normalized(),"bang":0.0})


func jumped() -> void:
	for bird in birds:
		bird.node.queue_free()
	birds.clear()


func _process(delta: float) -> void:
	var clock: float = storm.clock
	var eye := get_viewport().get_camera_3d()
	if not eye:
		return
	var at := eye.global_position
	var deep: float = storm.depth_at(at)
	var open := .15 if storm.sheltered else 1.0
	grit.emitting = deep>.08
	grit.amount_ratio = clampf(deep*(.35+.65*storm.gust)*open,.02,1)
	grit.global_position = at-DOWN*4
	skim.emitting = storm.wind>.2
	skim.amount_ratio = clampf(storm.wind,.05,1)
	skim.global_position = Vector3(at.x,.35,at.z)-DOWN*14
	roll_weeds(delta)
	tear(delta)
	if birds.is_empty() and clock>-78 and clock<-60:
		scatter()
	fly(delta)


func roll_weeds(delta: float) -> void:
	for i in rolling.size():
		var row: Dictionary = rolling[i]
		if storm.clock<row.wait or storm.wind<.12:
			continue
		var pace: float = storm.wind*row.pace*13
		row.beat += delta*pace*.8
		var step: Vector3 = (DOWN+DOWN.cross(Vector3.UP)*(sin(row.beat*.21+i)*.25+row.side))*pace*delta
		if (Engine.get_process_frames()+i)%5==0:
			var from: Vector3 = row.at+Vector3.UP*row.size
			row.side = move_toward(row.side,0,.08) if game.ray(from,from+DOWN*1.8,[]).is_empty() else (1.6 if i%2 else -1.6)
		row.at += step
		if row.at.dot(DOWN)>62:
			row.at = start_line() if storm.clock<Weather.HOLD else row.at-step
		var hop := absf(sin(row.beat*.5))*absf(sin(row.beat*.17+i))*1.1
		row.spin = Basis(DOWN.cross(Vector3.UP),-pace*delta/row.size)*row.spin
		weeds.multimesh.set_instance_transform(i,Transform3D(row.spin.orthonormalized().scaled(Vector3.ONE*row.size),row.at+Vector3.UP*(row.size*.9+hop)))


# It chatters, it lifts, it goes. Where it lands it stays.
func tear(delta: float) -> void:
	for row in tins:
		# A landed sheet stays still under Air until actual StormLand can
		# retain it. Retired rows are never dereferenced by the wind loop.
		if row.down:
			if row.get("pending_land",false):
				Landing.keep_when_ready(self,row,storm.land,storm.dust)
			continue
		if not is_instance_valid(row.get("node")) or row.node.is_queued_for_deletion():
			row.down = true
			continue
		var node: MeshInstance3D = row.node
		if not row.loose:
			var shake: float = maxf(storm.wind-.15,0)
			node.transform = row.seat*Transform3D(Basis(Vector3.RIGHT,-shake*.32*absf(sin(storm.clock*13+node.position.x))),Vector3.ZERO)
			row.bang -= delta
			if shake>.1 and row.bang<=0:
				row.bang = dice.randf_range(1.4,4.5)
				game.score.bank.at("storm.tin",node.global_position,linear_to_db(clampf(shake*1.4,.1,1)))
			if storm.clock>row.go and storm.wind>.45:
				row.loose = true
				row.speed = DOWN*7+Vector3.UP*dice.randf_range(2,4)
			continue
		row.speed += (DOWN*storm.wind*15-row.speed*Vector3(1,.35,1))*delta*1.3+Vector3.DOWN*4.2*delta
		var next: Vector3 = node.global_position+row.speed*delta
		node.rotate(row.turn,delta*row.speed.length()*.7)
		var hit: Dictionary = game.ray(node.global_position,next+row.speed.normalized()*.35,[])
		if hit:
			game.score.bank.at("storm.tin",hit.position,2)
			if hit.normal.y>.6 and row.speed.length()<11:
				row.down = true
				node.global_transform = Transform3D(Basis(Vector3.UP.cross(DOWN).normalized(),.04)*Basis(Vector3.UP,node.rotation.y),hit.position+Vector3.UP*.05)
				row.pending_land = true
				Landing.keep_when_ready(self,row,storm.land,storm.dust)
				continue
			row.speed = row.speed.bounce(hit.normal)*.42
		else:
			node.global_position = next
		if node.global_position.y<-2 or node.global_position.length()>95:
			row.down = true
			node.hide()


# Ravens know first. They come over low and fast from the south and do not stop.
func scatter() -> void:
	if not ResourceLoader.exists(RAVEN,"PackedScene"):
		return
	var pack: PackedScene = load(RAVEN)
	for i in 7 if cheap else 17:
		var node: Node3D = pack.instantiate()
		add_child(node)
		node.scale = Vector3.ONE*dice.randf_range(.24,.33)
		node.position = DOWN*-dice.randf_range(130,215)+DOWN.cross(Vector3.UP)*dice.randf_range(-34,34)+Vector3.UP*dice.randf_range(11,30)
		var life: AnimationPlayer = node.find_children("*","AnimationPlayer",true,false)[0]
		var clip := life.get_animation_list()[0]
		life.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		life.play(clip,-1,dice.randf_range(1.5,2.3))
		life.seek(dice.randf())
		for part in node.find_children("*","MeshInstance3D",true,false):
			part.layers |= Visuals.BOUNCED
		birds.append({"node":node,"pace":dice.randf_range(12,16),"beat":dice.randf()*TAU})


func fly(delta: float) -> void:
	for bird in birds.duplicate():
		var node: Node3D = bird.node
		bird.beat += delta
		var way := (DOWN+DOWN.cross(Vector3.UP)*sin(bird.beat*.7)*.30+Vector3.UP*sin(bird.beat*.9)*.10).normalized()
		var size := node.scale.x
		node.position += way*bird.pace*delta
		node.basis = (Basis.looking_at(way)*Basis(Vector3.BACK,cos(bird.beat*.7)*.35)).scaled(Vector3.ONE*size)
		if node.position.dot(DOWN)>260:
			node.queue_free()
			birds.erase(bird)


func finish() -> void:
	grit.emitting = false
	skim.emitting = false
