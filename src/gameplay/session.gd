extends Node3D

const MAG := 12
var player: FPSController
var convoy := ConvoyState.new()
var watch
# Active world style is distinct from the saved choice while Weather borrows the light.
var visual_preset := 0
var bag := InventoryState.new()
var weapon: Dictionary
var enemies := {}
var hp := 100
var ap := 100
var rounds := MAG
var delay := 0
var seat := 0
var hit := 0
var looted := {}
var message := ""
var ttl := 0
var modal := ""
var car
var corridor
var armory
var wrist := WristPad.new()
var sounds := FeelSounds.new()
var shake := CameraFeel.new(self)
var invincible := false
var pad
var progress := ProgressionState.new()
var conversation
var hud
var ticket
var yard
var town
var plots
var overview
var audio
var saves
var story: Story
var people: People
var score: Score
var fixtures: Fixtures
var storm: Weather
var director: Director
var news := News.new()
var reach := Interact.new(self)
# Townsfolk and guards hostiles may turn on.
var allies := []
var dummy
var front
var shell
var destination := {}
var targets := []
var cover_stacks: Array


# Packed builds carry the content folder inside; a checkout keeps it beside src.
static func content(path: String) -> String:
	return preload("res://content_path.gd").file(path)


func data(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(content(path+".json")))


func _ready() -> void:
	Feel.start(self)
	cover_stacks = data("zones/roundhouse_greybox").yard.stacks
	player = get_parent().get_node("Player")
	weapon = data("items/weapons").weapons[0]
	bag.setup(data("items/consumables_loot").items, {"caps":15,"metal_scrap":30,"food":2,"ammo":24,"wood_scrap":4,"circuitry":9,"rubber":3,"water":2})
	for enemy in data("enemies/enemies").enemies:
		enemies[enemy.id] = enemy
	progress.setup(data("perks/perks").perks)
	pad = preload("res://gameplay/field_pad.gd").new(self)
	audio = preload("res://gameplay/audio_hooks.gd").new()
	add_child(audio)
	saves = preload("res://gameplay/persistence.gd").new(self)
	dummy = spawn_enemy("raider",Vector3(4,0,12))
	hud = preload("res://gameplay/hud.gd").new()
	add_child(hud)
	news.setup(self)
	add_child(news)
	story = Story.new(self)
	add_child(story)
	conversation = preload("res://gameplay/conversation.gd").new(self)
	ticket = preload("res://gameplay/ticket.gd").new(self)
	plots = preload("res://gameplay/plots.gd").new(self)
	yard = preload("res://gameplay/settlement.gd").new()
	add_child(yard)
	armory = preload("res://gameplay/armory.gd").new()
	add_child(armory)
	add_child(plots)
	wrist.setup(self)
	player.camera.add_child(wrist)
	car = preload("res://vehicles/wasteland_vehicle.gd").new()
	add_child(car)
	add_child(preload("res://gameplay/dev_console.gd").new())
	overview = preload("res://gameplay/yard_map.gd").new()
	var map_layer := CanvasLayer.new()
	add_child(map_layer)
	map_layer.add_child(overview)
	corridor = preload("res://world/corridor.gd").new()
	add_child(corridor)
	var resolver = corridor.resolver
	resolver.bind_existing(get_parent().get_node("Locomotive6"),"landmark.locomotive","LS-2BF5EEFAF5",Vector3(3.2,4.6,18.5))
	resolver.bind_existing(car.bay.terminal,"prop.vehicle_terminal","LS-FFF4104FE5",Vector3(.68,1.28,.52))
	resolver.bind_existing(armory.bench,"prop.weapon_bench","LS-BFD9DDE9BF",Vector3(2,.93,.85))
	var dressing := YardSet.new()
	add_child(dressing)
	dressing.setup(self)
	town = Town.new()
	add_child(town)
	town.setup(self,data("towns/temple"))
	people = People.new(self)
	add_child(people)
	fixtures = Fixtures.new(self)
	add_child(fixtures)
	add_child(Sets.new(self))
	director = Director.new(self)
	add_child(director)
	score = Score.new(self)
	add_child(score)
	sounds.score = score
	storm = Weather.new(self)
	add_child(storm)
	# Activate only after the authoritative Weather and Hours exist.
	dressing.request_visual_preset(int(GameSettings.value("visual_preset")))
	# Optional recovered Afterstorm service; First Watch still owns the opening.
	if OS.get_environment("LONESTAR_AFTERSTORM_SERVICE")=="1":
		var service_path := "res://afterstorm/current_gameplay_service_access.gd" if OS.get_environment("LONESTAR_AFTERSTORM_GAMEPLAY_ONLY")=="1" else "res://afterstorm/current_service_access.gd"
		if ResourceLoader.exists(service_path,"GDScript"):
			add_child(load(service_path).new(self))
	# Only one title/pause owner; retain the existing GameShell outside Claude's Front mode.
	if not Front.wanted():
		shell = GameShell.new(self)
		add_child(shell)


func spawn_enemy(id: String, at: Vector3, mesh_path := "", proxy := {}) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.set_meta("enemy",id)
	body.set_meta("hp",int(enemies[id].max_hp))
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position.y = 1
	body.add_child(shape)
	if proxy.is_empty():
		Creatures.collide(body,shape,id)
	body.position = at
	add_child(body)
	if proxy.is_empty():
		preload("res://actors/humanoid.gd").setup(body,enemies[id],mesh_path)
	else:
		corridor.resolver.equip_actor(body,proxy)
	var brain := preload("res://actors/brain.gd").new()
	brain.name = "Brain"
	body.add_child(brain)
	brain.setup(body,self,enemies[id])
	targets.append(body)
	return body


func spawn_car() -> void:
	if not car.driving:
		car.position = car.HOME
		car.rotation = Vector3(0,car.HOME_YAW,0)
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO


func notify(text: String) -> void:
	message = text
	ttl = 125


func ray(origin: Vector3, end: Vector3, exclude: Array) -> Dictionary:
	var ids: Array[RID] = []
	ids.assign(exclude)
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin,end,1,ids))


func aim(distance: float):
	var eye := player.camera.global_position
	return ray(eye,eye-player.camera.global_basis.z*distance,[player.get_rid()]).get("collider")


func hurt(body: CharacterBody3D, amount: int) -> void:
	if not targets.has(body):
		return
	# A weakness on show counts for more.
	var remaining := int(body.get_meta("hp"))-roundi(amount*body.get_node("Brain").open)
	body.set_meta("hp",maxi(remaining,0))
	body.get_node("Brain").hurt(remaining)
	if remaining <= 0:
		if body.has_meta("unique_sector"):
			saves.deltas.record(body.get_meta("unique_sector"),body.get_meta("instance_id"),{"kind":"killed"})
		targets.erase(body)
		body.collision_layer = 0
		# A corpse still scans, and that alone would stop the truck dead.
		body.add_collision_exception_with(car)
		var threat: int = int(enemies[body.get_meta("enemy")].get("threat",1))
		var xp := 120 if threat>7 else 45 if threat>4 else 20
		progress.gain(xp)
		notify("Target down   +%d XP" % xp)


func gun_damage() -> int:
	return int(weapon.game_damage)+progress.bonus("damage")+(5 if armory.has_mod("heavy_receiver") else 0)


func pick_perk(id: String) -> bool:
	if not progress.pick(id):
		return false
	bag.capacity = progress.bonus("capacity")
	return true


func shoot() -> bool:
	if hp == 0 or modal or delay > 0:
		return false
	if rounds == 0:
		notify("Empty   ·   R  Reload" if bag.count(weapon.ammo_id)>0 else "No reserve ammo")
		return false
	if ap < maxi(0,int(weapon.energy_cost)-progress.bonus("ap")):
		notify("Low AP   ·   Recover")
		return false
	if seat > 0:
		return false
	delay = int(weapon.cooldown_ticks)
	ap -= maxi(0,int(weapon.energy_cost)-progress.bonus("ap"))
	rounds -= 1
	armory.fire()
	return true


func reload_weapon() -> bool:
	if hp <= 0 or modal:
		return false
	if rounds >= armory.capacity():
		notify("Magazine full")
		return false
	var n := mini(armory.capacity()-rounds,bag.count(weapon.ammo_id))
	if n <= 0 or not bag.exchange({weapon.ammo_id:-n}):
		notify("No reserve ammo")
		return false
	rounds += n
	audio.spatial("combat.reload",player.camera.global_position)
	delay = 18-progress.bonus("reload")
	# The gun is out of the fight until the magazine is home.
	seat = maxi(delay,ceili(armory.view.seating()*60)-progress.bonus("reload"))
	armory.aiming = false
	armory.view.begin_reload(n)
	return true


# `from` is where it came from, when anybody knows.
func damage(amount: int, from: Variant = null) -> void:
	if car.driving:
		car.hp = maxi(0,car.hp-amount)
		return
	if invincible:
		return
	hp = maxi(0,hp-maxi(amount-progress.bonus("resist"),0))
	shake.hurt(amount,from)


func heal() -> bool:
	return consume("food")


func consume(id: String) -> bool:
	if hp <= 0 or id not in ["food","water"]:
		return false
	if (hp >= progress.max_hp() if id=="food" else ap >= 100) or not bag.exchange({id:-1}):
		return false
	if id=="water":
		ap = mini(100,ap+45)
	else:
		hp = mini(progress.max_hp(),hp+int(bag.catalog.food.restore_hp)+progress.bonus("healing"))
	return true


func focus() -> String:
	return reach.focus()


func interact() -> bool:
	return reach.use()


func _physics_process(_delta: float) -> void:
	delay = maxi(0,delay-1)
	seat = maxi(0,seat-1)
	hit = maxi(0,hit-1)
	ttl = maxi(0,ttl-1)
	if delay == 0 and pad.tab < 0:
		ap = mini(100,ap+1)
	hud.tick(self)

