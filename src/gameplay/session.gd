extends Node3D

const MAG := 12
var player: FPSController
var bag := InventoryState.new()
var weapon: Dictionary
var enemies := {}
var hp := 100
var ap := 100
var rounds := MAG
var delay := 0
var hit := 0
var looted := {}
var message := ""
var ttl := 0
var modal := ""
var car
var story := preload("res://campaign/story.gd").new()
var hub := preload("res://world/boneyard.gd").new()
var corridor
var armory
var sounds := FeelSounds.new()
var shake := CameraFeel.new(self)
var shell
var invincible := false
var pad
var progress := ProgressionState.new()
var conversation
var hud
var ticket
var yard
var overview
var audio
var saves
var dummy
var destination := {}
var targets := []
var cover_stacks: Array


func data(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ContentPath.resolve(""+path+".json")))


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
	conversation = preload("res://gameplay/conversation.gd").new(self)
	ticket = preload("res://gameplay/ticket.gd").new(self)
	yard = preload("res://gameplay/settlement.gd").new()
	add_child(yard)
	armory = preload("res://gameplay/armory.gd").new()
	add_child(armory)
	car = preload("res://vehicles/wasteland_vehicle.gd").new()
	add_child(car)
	add_child(preload("res://gameplay/dev_console.gd").new())
	overview = preload("res://gameplay/yard_map.gd").new()
	var map_layer := CanvasLayer.new()
	add_child(map_layer)
	map_layer.add_child(overview)
	corridor = preload("res://world/corridor.gd").new()
	add_child(corridor)
	hub.setup(self)
	add_child(story)
	var resolver = corridor.resolver
	resolver.bind_existing(get_parent().get_node("Locomotive6"),"landmark.locomotive","LS-2BF5EEFAF5",Vector3(3.2,4.6,18.5))
	resolver.bind_existing(car.bay.terminal,"prop.vehicle_terminal","LS-FFF4104FE5",Vector3(.68,1.28,.52))
	resolver.bind_existing(armory.bench,"prop.weapon_bench","LS-BFD9DDE9BF",Vector3(2,.93,.85))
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
		car.rotation = Vector3.ZERO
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
	var remaining := int(body.get_meta("hp"))-amount
	body.set_meta("hp",maxi(remaining,0))
	body.get_node("Brain").hurt(remaining)
	if remaining <= 0:
		if body.has_meta("unique_sector"):
			saves.deltas.record(body.get_meta("unique_sector"),body.get_meta("instance_id"),{"kind":"killed"})
		targets.erase(body)
		body.collision_layer = 0
		progress.gain(20)
		if body.get_meta("boss",false):
			story.record("overlord")
		notify("Target down   +20 XP")


func gun_damage() -> int:
	return int(weapon.game_damage)+(5 if story.has("ordination") else 0)+(3 if story.has("families_2") else 0)+progress.bonus("damage")+(5 if armory.has_mod("heavy_receiver") else 0)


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
	if ap < weapon.energy_cost:
		notify("Low AP   ·   Recover")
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
	armory.aiming = false
	armory.view.begin_reload(n)
	return true


func damage(amount: int) -> void:
	if car.driving:
		car.hp = maxi(0,car.hp-amount)
		return
	if invincible:
		return
	hp = maxi(0,hp-maxi(amount-progress.bonus("resist"),0))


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
		hp = mini(progress.max_hp(),hp+int(bag.catalog.food.restore_hp)+progress.bonus("healing")+(15 if story.has("families_1") else 0))
	return true


func focus() -> String:
	if car.driving:
		return "Exit    C) Camera    Space) Handbrake"
	if player.position.distance_to(get_parent().get_node("Breach").position)<2.5:
		return "Preview I-20 exit"
	var body = aim(3.5)
	if body and body.has_meta("local_contact"):
		return body.prompt()
	if body and body.has_meta("ranger_contact"):
		return preload("res://world/rangers/commissary.gd").prompt(self,body)
	if body and body.has_meta("rose_contact"):
		return "Talk to Sister Luz"
	if body and body.get_meta("piece","")=="boxcar_gate":
		return "Close boxcar gate" if body.get_meta("opened") else "Open boxcar gate"
	if body and body.get_meta("asset_tag","") in ["landmark.vault25_door","landmark.corporate_vault"]:
		return "Open vault"
	if body and body.has_meta("resource_id"):
		return "Salvage "+body.get_meta("resource_id")
	if body and body.has_meta("asset_tag") and body.has_meta("label"):
		if body.get_meta("asset_tag") in ["npc.mr_handy_randy","prop.reactor_core"]:
			return "Check "+body.get_meta("label")
	if body and body.has_meta("pickup"):
		return "Collect "+pad.items[body.get_meta("pickup")].name
	if body == car:
		return "Drive    T) Trunk"
	if body == car.bay.terminal:
		return "Vehicle Bay"
	if body == armory.bench:
		return "Modify weapon"
	if body == conversation.dealer:
		return "Talk to the Dealer"
	if body and body.name == &"Ticket":
		return "Talk to Randy" if hub.eye.visible else "Reactivate Randy"
	if body and body.name in [&"Locomotive6",&"BoilerValves"] and ticket.quest.stage == "inspect":
		return "Read No. 6 maintenance tag"
	if body and body.name == &"SupplyLocker" and not looted.has("locker"):
		return "Loot supply locker"
	return ""


func interact() -> bool:
	if yard.selected >= 0:
		return false
	if hp == 0 or modal:
		return false
	var gate = aim(3.5)
	if gate and gate.has_meta("local_contact"):
		return gate.respond(self)
	if gate and gate.has_meta("ranger_contact"):
		return preload("res://world/rangers/commissary.gd").report(self,gate)
	if gate and gate.has_meta("rose_contact"):
		return corridor.south.talk()
	if gate and gate.get_meta("piece","")=="boxcar_gate":
		return yard.toggle_gate(gate)
	if focus()=="Open vault":
		return saves.open_door(aim(3.5))
	if focus().begins_with("Salvage "):
		return saves.salvage(aim(3.5))
	if focus().begins_with("Check "):
		notify("Randy   ·   Brazos Boneyard   /   Reactor "+str(ticket.quest.stage)+"   /   Assaults held "+str(yard.defense.completed))
		return true
	if focus().begins_with("Collect "):
		return pad.collect(aim(3.5).get_meta("pickup"))
	if focus() == "Preview I-20 exit":
		if not progress.discovered:
			progress.discovered = true
			progress.gain(40)
		destination = data("zones/i20_corridor")
		notify("I-20 Corridor   ·   Route surveyed")
		return destination.has("player") and destination.has("boxes")
	if aim(3.5)==car:
		return car.enter_vehicle()
	if aim(3.5)==car.bay.terminal:
		car.bay.open("mounts")
		return true
	if focus() == "Modify weapon":
		armory.open()
		return true
	if focus() == "Talk to the Dealer":
		return conversation.start("dealer")
	if focus() in ["Reactivate Randy","Talk to Randy"]:
		saves.deltas.record("boneyard","randy_awake",{"kind":"opened"})
		hub.sync(self)
		conversation.focus(get_parent().get_node("Ticket"))
		return ticket.open_cue("start")
	if focus() == "Read No. 6 maintenance tag":
		return ticket.inspect_tag()
	if focus() == "Loot supply locker" and bag.exchange({"ammo":12,"metal_scrap":8,"food":1}):
		looted["locker"] = true
		notify("+12 Ammo   +8 Metal   +1 Food")
		return true
	return false


func _physics_process(_delta: float) -> void:
	delay = maxi(0,delay-1)
	hit = maxi(0,hit-1)
	ttl = maxi(0,ttl-1)
	if delay == 0 and pad.tab < 0:
		ap = mini(100,ap+1)
	hud.update_info(self)
