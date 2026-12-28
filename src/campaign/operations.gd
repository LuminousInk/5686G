extends RefCounted

const Cast = preload("res://world/population/cast.gd")

const BATTLES := {"ambush":2,"module":3,"compliance":2,"overlord":1,"dam":1,
	"cave":2,"toll":3,"convoy":3,"pilgrims":2,"slavers":3}
var story
var game
var enemies := {}
var gates := []
var gate := 0
var race_time := 0.
var flame := false
var cooldown := 0.
var allies: Array[Node3D] = []


func setup(owner_story) -> void:
	story = owner_story
	game = story.game
	for obj in game.data("zones/cota").objects:
		if obj.asset_tag=="landmark.race_track":
			gates.append(obj.transform.pos)


func reset() -> void:
	enemies.clear()
	gate = 0
	flame = false
	for unit in allies:
		if is_instance_valid(unit):
			unit.queue_free()
	allies.clear()
	game.ticket.pilot.visible = story.has("reactor") or game.ticket.quest.flags.has("pilot_light_resolved")


func engage(flag: String,distance: float) -> void:
	if distance>54. or game.yard.defense.active:
		return
	var alive := 0
	for i in int(BATTLES[flag]):
		var uid := "raid_"+flag+"_"+str(i)
		if story.has(uid):
			continue
		alive += 1
		if is_instance_valid(enemies.get(uid)):
			continue
		var point: Vector3 = story.marker.position
		point += Vector3(2.5*i-1.,.5,3.+i)
		if flag=="module":
			point = game.corridor.sectors.location("poseidon",[-18+i*2,.4,-9])
		if flag=="overlord":
			point = game.corridor.sectors.location("dealey",[55,.4,6])
		if flag=="convoy":
			point = game.corridor.sectors.location("nukees",[15+i*3,.4,-29])
		if flag=="ambush":
			point = Vector3(6+i*3,.3,16+i*2)
		var kind := "security_bot" if flag in ["compliance","module"] else ("raider" if flag=="ambush" else "raider_veteran")
		var model := {}
		if flag=="overlord" and Cast.ready() and Cast.records.has("foundry"):
			model = game.corridor.resolver.spec("npc.hephaestus",Vector3(1.08,2.29,.81),Color("763325"),"Overlord Hephaestus")
			model.instance_id = "dealey_hephaestus_22"
		var enemy: CharacterBody3D = game.spawn_enemy(kind,point,"",model)
		enemy.set_meta("unique_sector","boneyard")
		enemy.set_meta("instance_id",uid)
		enemies[uid] = enemy
		if flag=="overlord":
			boss(enemy)
		elif flag=="compliance":
			game.hub.sign_at(enemy,"COMPLIANCE",Vector3.UP*2.35)
	if alive==0:
		story.advance(flag)


func boss(actor: CharacterBody3D) -> void:
	actor.set_meta("hp",450)
	actor.set_meta("boss",true)
	game.hub.sign_at(actor,"OVERLORD HEPHAESTUS",Vector3.UP*2.7)
	if actor.has_node("VisualRoot/foundry"):
		actor.get_node("VisualRoot").rotation.y = PI
		return
	for side in [-1,1]:
		game.hub.part(actor,Vector3(side*.41,1.56,0),Vector3(.55,.48,.72),"743827",true)


func race(dt: float) -> void:
	if not game.car.driving:
		gate = 0
		story.marker.position = story.where(story.current)
		return
	if gate>0:
		race_time -= dt
		story.caption = "Gate %d    %ds"%[gate+1,ceili(race_time)]
		if race_time<=0.:
			game.notify("Time expired. Return to the first gate.")
			gate = 0
	var p: Vector3 = game.corridor.sectors.location("cota",gates[gate%gates.size()])
	story.marker.position = p
	if game.car.position.distance_to(p)>12:
		return
	if gate==0:
		race_time = 90.
		game.notify("COTA    /    One lap, 90 seconds")
	if gate>=gates.size():
		story.advance("race")
		gate = 0
		return
	if gate in [8,24,40]:
		game.car.hp = maxi(1,game.car.hp-9)
		game.audio.spatial("combat.gunshot",p)
		game.notify("Trackside ambush   /   Hull −9")
	gate += 4


func defenders(dt: float) -> void:
	var wave = game.yard.defense
	if not wave.active:
		if not allies.is_empty():
			for ally in allies:
				ally.queue_free()
			allies.clear()
		return
	if allies.is_empty():
		var roster := []
		if story.has("invoice"):
			roster.append_array(["securitron_wattz","protectron"])
		if story.has("deliverance"):
			roster.append_array(["mother_superia","mother_superia"])
		if story.has("families_3"):
			roster.append("cutter_rawls")
		for role in roster:
			var spec: Dictionary = game.corridor.resolver.spec("npc."+role,Vector3(.7,1.8,.6),Color("704139"),"Defender")
			spec.collision = "none"
			var unit: Node3D = game.corridor.resolver.create(spec)
			unit.position = Vector3(-6.+allies.size()*3,0,7)
			game.add_child(unit)
			allies.append(unit)
	cooldown -= dt
	if cooldown>0:
		return
	cooldown = 1.3
	for unit in allies:
		for actor in wave.attackers:
			if is_instance_valid(actor) and game.targets.has(actor) and actor.visible:
				unit.look_at(actor.position+Vector3.UP*.2)
				game.hurt(actor,9)
				break


func update(dt: float) -> void:
	defenders(dt)
	if story.current.get("mode","")=="race":
		race(dt)
	for uid in enemies.keys():
		var actor = enemies[uid]
		if not is_instance_valid(actor) or not game.targets.has(actor):
			enemies.erase(uid)
			continue
		var delta: Vector3 = game.player.position-actor.position
		if delta.length()>150:
			game.targets.erase(actor)
			actor.queue_free()
			enemies.erase(uid)
			continue
		if not actor.get_node("Brain").act():
			actor.velocity = (delta*Vector3(1,0,1)).normalized()*3.45
			actor.velocity.y = -4
			actor.move_and_slide()


func burn(eye: Camera3D,aim: Vector3) -> void:
	for actor in game.targets.duplicate():
		if not is_instance_valid(actor) or not actor.visible:
			continue
		var target: Vector3 = actor.global_position+Vector3.UP
		var ray := eye.global_position.direction_to(target)
		if ray.dot(aim)>.92 and eye.global_position.distance_to(target)<12.:
			if game.ray(eye.global_position,target,[game.player.get_rid()]).get("collider")==actor:
				game.hurt(actor,34)
				game.hit = 9
	for i in 7:
		var jet := MeshInstance3D.new()
		var shape := SphereMesh.new()
		var mat := StandardMaterial3D.new()
		mat.emission_enabled = true
		mat.emission = Color("ff631b") if i%2 else Color("ffb535")
		mat.emission_energy_multiplier = 2.
		shape.material = mat
		jet.mesh = shape
		game.add_child(jet)
		jet.position = game.armory.muzzle.global_position
		jet.scale = Vector3.ONE*.07
		var point := jet.position+aim*(5.+i)+Vector3(randf_range(-1,1),randf_range(-.2,1),randf_range(-1,1))
		var tween := jet.create_tween()
		tween.tween_property(jet,"position",point,.23)
		tween.parallel().tween_property(jet,"scale",Vector3.ONE*.6,.18)
		tween.tween_callback(jet.queue_free)
