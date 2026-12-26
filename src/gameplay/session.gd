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


func data(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://../content/"+path+".json")))


func _ready() -> void:
	player = get_parent().get_node("Player")
	weapon = data("items/weapons").weapons[0]
	bag.setup(data("items/consumables_loot").items, {"caps":15,"metal_scrap":30,"food":2,"ammo":24,"wood_scrap":4,"circuitry":6,"rubber":3,"water":2})
	for enemy in data("enemies/enemies").enemies:
		enemies[enemy.id] = enemy
	progress.setup(data("perks/perks").perks)
	mount_weapon()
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
	overview = preload("res://gameplay/yard_map.gd").new()
	var map_layer := CanvasLayer.new()
	add_child(map_layer)
	map_layer.add_child(overview)


func mount_weapon() -> void:
	var view := Visuals.pivot(player.camera,"WeaponView",Vector3(.22,-.2,-.35))
	var visual := Visuals.pivot(view,"VisualRoot")
	if Visuals.mount(visual,weapon,["MuzzlePoint"]):
		return
	weapon_block(visual)
	Visuals.pivot(visual,"MuzzlePoint",Vector3(0,0,-.2))


func weapon_block(parent: Node3D) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = Vector3(.05,.08,.4)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)


func spawn_enemy(id: String, at: Vector3, mesh_path := "") -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.set_meta("enemy",id)
	body.set_meta("hp",int(enemies[id].max_hp))
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position.y = 1
	body.add_child(shape)
	# glTF humanoids face +Z. Godot bodies face -Z.
	var visual := Visuals.pivot(body,"VisualRoot")
	visual.rotation.y = PI
	visual.set_meta("profile",SkeletonProfileHumanoid.new())
	var spec: Dictionary = enemies[id] if mesh_path.is_empty() else {"mesh_path":mesh_path}
	if not Visuals.mount(visual,spec):
		var mesh := MeshInstance3D.new()
		mesh.mesh = CapsuleMesh.new()
		mesh.position.y = 1
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("ab4229") if id.begins_with("raider") else Color("74834e")
		mesh.material_override = mat
		visual.add_child(mesh)
	add_child(body)
	body.position = at
	targets.append(body)
	return body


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
	if remaining <= 0:
		targets.erase(body)
		body.collision_layer = 0
		body.queue_free()
		progress.gain(20)
		notify("Target down   +20 XP")


func gun_damage() -> int:
	return int(weapon.game_damage)+progress.bonus("damage")


func pick_perk(id: String) -> bool:
	if not progress.pick(id):
		return false
	bag.capacity = progress.bonus("capacity")
	return true


func shoot() -> bool:
	if hp == 0 or modal or delay > 0 or ap < weapon.energy_cost:
		return false
	if rounds == 0:
		notify("Empty   ·   R  Reload")
		return false
	delay = int(weapon.cooldown_ticks)
	ap -= maxi(0,int(weapon.energy_cost)-progress.bonus("ap"))
	rounds -= 1
	audio.cue("combat.gunshot")
	var body = aim(90)
	if targets.has(body):
		hurt(body,gun_damage())
		hit = 9
		audio.cue("combat.hit_confirm")
	return true


func reload_weapon() -> bool:
	var n := mini(MAG-rounds,bag.count(weapon.ammo_id))
	if hp <= 0 or modal or n == 0 or not bag.exchange({weapon.ammo_id:-n}):
		return false
	rounds += n
	audio.cue("combat.reload")
	delay = 18-progress.bonus("reload")
	return true


func damage(amount: int) -> void:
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
		hp = mini(progress.max_hp(),hp+int(bag.catalog.food.restore_hp)+progress.bonus("healing"))
	return true


func focus() -> String:
	if player.position.distance_to(get_parent().get_node("Breach").position)<2.5:
		return "Preview I-20 exit"
	var body = aim(3.5)
	if body and body.has_meta("pickup"):
		return "Collect "+pad.items[body.get_meta("pickup")].name
	if body == conversation.dealer:
		return "Talk to the Dealer"
	if body and body.name == &"Ticket":
		return "Talk to Ticket"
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
	if focus().begins_with("Collect "):
		return pad.collect(aim(3.5).get_meta("pickup"))
	if focus() == "Preview I-20 exit":
		if not progress.discovered:
			progress.discovered = true
			progress.gain(40)
		destination = data("zones/i20_corridor")
		notify("I-20 Corridor   ·   Route surveyed")
		return destination.has("player") and destination.has("boxes")
	if focus() == "Talk to the Dealer":
		return conversation.start("dealer")
	if focus() == "Talk to Ticket":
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
