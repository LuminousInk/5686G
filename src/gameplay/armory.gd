extends Node3D

const MODS := {
	"heavy_receiver":{"metal_scrap":5,"rubber":1},
	"extended_mag":{"metal_scrap":4,"wood_scrap":2},
	"optic":{"metal_scrap":2,"circuitry":2},
	"compensator":{"metal_scrap":3,"rubber":2}
}
var game
var weapons: Array
var clips := {}
var upgrades := {}
var aiming := false
var kick := 0.0
var view: Node3D
var muzzle: Node3D
var flash: OmniLight3D
var sparks := []
var marks := []
var cursor := 0
var bench: StaticBody3D
var active := false


func _ready() -> void:
	game = get_parent()
	weapons = game.data("items/weapons").weapons
	for spec in weapons:
		upgrades[spec.id] = []
		clips[spec.id] = 0
	view = Visuals.pivot(game.player.camera,"WeaponView")
	equip(0)
	var zone = game.get_parent()
	var top := BoxMesh.new()
	top.size = Vector3(2,.93,.85)
	var shape := BoxShape3D.new()
	shape.size = top.size
	zone.spawn("Workbench",Vector3(8,.465,14),top,Color("695341"),shape)
	bench = zone.get_node("Workbench")
	game.yard.block(bench,Vector3(.4,.22,.25),Vector3(.53,.57,0),Color("356073"))
	for i in 8:
		var spark := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = .045
		mesh.height = .09
		var mat := StandardMaterial3D.new()
		mat.emission_enabled = true
		mat.emission = Color("ff9033")
		mat.emission_energy_multiplier = 6
		mesh.material = mat
		spark.mesh = mesh
		spark.visible = false
		add_child(spark)
		sparks.append(spark)
		var mark := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(.052,.052)
		var soot := StandardMaterial3D.new()
		soot.albedo_color = Color("241e17")
		quad.material = soot
		mark.mesh = quad
		mark.hide()
		add_child(mark)
		marks.append(mark)


func equip(index: int) -> bool:
	if index<0 or index>=weapons.size():
		return false
	clips[game.weapon.id] = game.rounds
	game.weapon = weapons[index]
	game.rounds = clips[game.weapon.id]
	for child in view.get_children():
		child.free()
	var root := Visuals.pivot(view,"VisualRoot")
	if not Visuals.mount(root,game.weapon,["MuzzlePoint"]):
		game.yard.block(root,Vector3(.065,.08,.35+index*.05),Vector3.ZERO,Color("483f36"))
		game.yard.block(root,Vector3(.05,.08,.08),Vector3(0,-.075,.09),Color("90593c"))
		Visuals.pivot(root,"MuzzlePoint",Vector3(0,0,-.2-index*.025))
	muzzle = root.find_child("MuzzlePoint",true,false)
	flash = OmniLight3D.new()
	flash.light_color = Color("ffb364")
	flash.omni_range = 3
	flash.light_energy = 0
	muzzle.add_child(flash)
	view.position = Vector3(.22,-.2,-.35)
	return true


func has_mod(id: String) -> bool:
	return id in upgrades[game.weapon.id]


func capacity() -> int:
	return 18 if has_mod("extended_mag") else 12


func open() -> void:
	active = true
	game.conversation.focus(bench)
	var lines := PackedStringArray(["WORKBENCH    /    "+game.weapon.name,"Damage %d    Magazine %d" % [game.gun_damage(),capacity()]])
	for id in MODS:
		var cost := PackedStringArray()
		for key in MODS[id]:
			cost.append("%d %s" % [MODS[id][key],key.capitalize()])
		lines.append("%d   %s   •   %s" % [lines.size()-1,id.capitalize(),"Installed" if has_mod(id) else ", ".join(cost)])
	game.modal = "\n\n".join(lines)+"\n\nEsc    Leave"


func install(id: String) -> bool:
	if not active or not MODS.has(id) or has_mod(id) or game.player.position.distance_to(bench.position)>4:
		return false
	if not game.bag.exchange(InventoryState.payment(MODS[id])):
		return false
	upgrades[game.weapon.id].append(id)
	open()
	return true


func fire() -> void:
	flash.light_energy = 5
	kick = minf(.14,kick+(.018 if has_mod("compensator") else .045))
	game.audio.spatial("combat.gunshot",muzzle.global_position)
	var eye: Camera3D = game.player.camera
	var aim := -eye.global_basis.z.rotated(eye.global_basis.x,kick*.22)
	var hit: Dictionary = game.ray(eye.global_position,eye.global_position+aim*90,[game.player.get_rid()])
	if hit.is_empty():
		return
	var mark: MeshInstance3D = marks[cursor]
	mark.visible = hit.collider is StaticBody3D and not hit.collider.has_meta("piece") and not hit.collider.has_meta("pickup")
	if mark.visible:
		var normal: Vector3 = hit.normal
		mark.position = hit.position+normal*.004
		mark.look_at(mark.position+normal,Vector3.RIGHT if abs(normal.y)>.98 else Vector3.UP,true)
	var spark: MeshInstance3D = sparks[cursor]
	cursor = (cursor+1)%sparks.size()
	spark.position = hit.position+hit.normal*.04
	spark.scale = Vector3.ONE
	spark.show()
	var tween := create_tween()
	tween.tween_property(spark,"scale",Vector3.ONE*.03,.14)
	tween.tween_callback(spark.hide)
	if game.targets.has(hit.collider):
		game.hurt(hit.collider,game.gun_damage())
		game.hit = 9
		game.audio.cue("combat.hit_confirm")


func can_aim() -> bool:
	return (not get_tree().paused and game.hp > 0 and not game.modal and not active
		and game.pad.tab < 0 and game.yard.selected < 0 and not game.car.driving
		and not game.car.bay.screen and not game.overview.visible and not game.corridor.atlas.visible
		and not get_node("/root/LimboConsole").is_open())


func _process(delta: float) -> void:
	if not can_aim():
		aiming = false
	var ads: bool = aiming
	var fov := 37.0 if has_mod("optic") else 54.0
	var eye: Camera3D = game.player.camera
	eye.fov = lerpf(eye.fov,fov if ads else 78.0,1-exp(-15*delta))
	var offset := Vector3(0,-.07,-.33) if ads else Vector3(.22,-.2,-.35)
	view.position = view.position.lerp(offset+Vector3.BACK*kick,1-exp(-23*delta))
	view.rotation.x = kick
	kick = move_toward(kick,0,delta*.32)
	flash.light_energy = move_toward(flash.light_energy,0,delta*69)


func snapshot() -> Dictionary:
	clips[game.weapon.id] = game.rounds
	return {"clips":clips.duplicate(),"mods":upgrades.duplicate(true)}


func valid(state: Dictionary, id: String) -> bool:
	if not clips.has(id):
		return false
	if state.armory==null:
		state.armory = {"clips":{},"mods":{}}
		for key in clips:
			state.armory.clips[key] = state.rounds if key==id else 0
			state.armory.mods[key] = []
	var data = state.armory
	if not SaveManager.exact(data,["clips","mods"]) or not SaveManager.exact(data.clips,clips.keys()) or not SaveManager.exact(data.mods,clips.keys()):
		return false
	for key in clips:
		var ids = data.mods[key]
		if not ids is Array or not SaveManager.integer(data.clips[key],0,18 if "extended_mag" in ids else 12):
			return false
		for mod in ids:
			if not MODS.has(mod) or ids.count(mod)>1:
				return false
	return data.clips[id]==state.rounds


func restore(data: Dictionary, id: String) -> void:
	for mark in marks:
		mark.hide()
	upgrades = data.mods
	for key in clips:
		clips[key] = int(data.clips[key])
	game.rounds = clips[game.weapon.id]
	equip(clips.keys().find(id))
	active = false
	aiming = false
