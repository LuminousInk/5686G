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
var zoom := 78.0
var view := Viewmodel.new()
var vfx := WeaponVfxPool.new()
var bloom := 0.0
# Last confirmed hit: body, head or kill, and how long its marker has left.
var mark := ""
var mark_left := 0.0
var bench: StaticBody3D
var active := false


func _ready() -> void:
	game = get_parent()
	weapons = game.data("items/weapons").weapons
	for spec in weapons:
		upgrades[spec.id] = []
		clips[spec.id] = 0
	add_child(vfx)
	vfx.arrived.connect(func(kind, at): game.sounds.at(kind,at))
	view.setup(game)
	game.player.camera.add_child(view)
	# The shared lens only drives depth of field. Keep held weapons in focus.
	game.get_parent().lighting.exposure.frustum_focal_length = 4
	equip(0)
	var zone = game.get_parent()
	var top := BoxMesh.new()
	top.size = Vector3(2,.93,.85)
	var shape := BoxShape3D.new()
	shape.size = top.size
	zone.spawn("Workbench",Vector3(8,.465,14),top,Color("695341"),shape)
	bench = zone.get_node("Workbench")
	if Visuals.mount(bench,{"mesh_path":"res://archive/prop/workbench.gltf"}):
		bench.get_node("Mesh").hide()
	else:
		game.yard.block(bench,Vector3(.4,.22,.25),Vector3(.53,.57,0),Color("356073"))


func equip(index: int) -> bool:
	if index<0 or index>=weapons.size():
		return false
	var changed: bool = game.weapon.id!=weapons[index].id
	clips[game.weapon.id] = game.rounds
	game.weapon = weapons[index]
	game.rounds = clips[game.weapon.id]
	aiming = aiming and not changed
	view.show_weapon(index,changed)
	return true


func has_mod(id: String) -> bool:
	return id in upgrades[game.weapon.id]


func capacity() -> int:
	return 18 if has_mod("extended_mag") else 12


func open() -> void:
	active = true
	game.conversation.focus(bench)
	game.modal = "WORKBENCH / "+game.weapon.name


func install(id: String) -> bool:
	if not active or not MODS.has(id) or has_mod(id) or game.player.position.distance_to(bench.position)>4:
		return false
	if not game.bag.exchange(InventoryState.payment(MODS[id])):
		return false
	upgrades[game.weapon.id].append(id)
	open()
	return true


func profile() -> Dictionary:
	return Feel.guns[game.weapon.id]


# Half-angle of the shot cone in radians. A first shot standing still goes exactly where the reticle points.
func spread() -> float:
	var walk := Vector2(game.player.velocity.x,game.player.velocity.z).length()/7.0
	var air := 0.0 if game.player.is_on_floor() else .6
	return deg_to_rad((bloom*1.5+walk*1.3+air)*profile().spread*Feel.live.bloom)*(.12 if aiming else 1.0)


func fire() -> void:
	var soft := has_mod("compensator")
	var spec := profile()
	var off := spread()
	# This round leaves where the reticle is. Its kick only moves the next one.
	var lift := kick*.22
	kick = minf(.14,kick+(.018 if soft else .045)*Feel.live.climb)
	bloom = minf(1,bloom+.3*spec.spread)
	game.audio.spatial("combat.gunshot",view.muzzle.global_position,spec.voice)
	game.shake.add(spec.trauma*(.5 if soft else 1.0))
	var eye: Camera3D = game.player.camera
	var aim := -eye.global_basis.z.rotated(eye.global_basis.x,lift)
	var pellets: int = spec.get("pellets",1)
	for i in pellets:
		cast(eye,aim,off+deg_to_rad(spec.get("scatter",0.0)),spec,soft,pellets,i==0)


# One ray of a shot. Pellets share the damage, and only the first throws brass and a flash.
func cast(eye: Camera3D, aim: Vector3, off: float, spec: Dictionary, soft: bool, pellets: int, first: bool) -> void:
	if off>0:
		aim = aim.rotated(eye.global_basis.x,randfn(0,off*.4)).rotated(eye.global_basis.y,randfn(0,off*.4))
	var far := eye.global_position+aim*90
	var hit: Dictionary = game.ray(eye.global_position,far,[game.player.get_rid()])
	var end: Vector3 = hit.get("position",far)
	var body = hit.get("collider")
	var kind := Feel.surface(body)
	var normal: Vector3 = hit.get("normal",Vector3.UP)
	var fixed: bool = (body is StaticBody3D and not body.has_meta("piece") and not body.has_meta("pickup")) or (body!=null and body.is_class("Terrain3D"))
	if first:
		view.fire(end,soft,spec)
	if view.laser:
		# Light arrives at once.
		if kind:
			vfx.burst(kind,end,normal)
			if fixed:
				vfx.hole(kind,end,normal)
			game.sounds.at(kind,end)
	else:
		var tip := view.on_screen(view.muzzle.global_position)
		var tint := Color(String(spec.tracer))
		if first:
			vfx.muzzle(view.muzzle,tip,tint)
		vfx.shoot(tip,end,normal,kind,fixed,tint,spec.speed)
		var right := eye.global_basis.x
		if first:
			vfx.eject(tip+eye.global_basis.z*.12+right*.02,right*randf_range(1.4,2.2)+Vector3.UP*randf_range(1.3,2)+game.player.velocity,game.player.global_position.y)
	if body!=null and game.targets.has(body):
		confirm(body,hit.position,ceili(game.gun_damage()/float(pellets)))


# Mark a hit on the reticle. A head hit has its own mark and sound but does no extra damage.
func confirm(body: CharacterBody3D, at: Vector3, amount: int) -> void:
	var top: float = body.get_child(0).position.y*2
	mark = "head" if at.y-body.global_position.y>top*.77 else "body"
	game.hurt(body,amount)
	if int(body.get_meta("hp"))<=0:
		mark = "kill"
	mark_left = .42 if mark=="kill" else .26
	game.hit = 9
	game.audio.cue("combat.hit_confirm")
	if mark!="body":
		game.sounds.cue(mark)


func can_aim() -> bool:
	return (not get_tree().paused and game.hp > 0 and not game.modal and not active
		and game.pad.tab < 0 and game.yard.selected < 0 and not game.car.driving
		and not game.car.bay.screen and not game.plots.desk.screen and not game.overview.visible and not game.corridor.atlas.visible
		and not get_node("/root/LimboConsole").is_open())


func _process(delta: float) -> void:
	if not can_aim():
		aiming = false
	var fov := 37.0 if has_mod("optic") else 54.0
	var eye: Camera3D = game.player.camera
	zoom = lerpf(zoom,fov if aiming else 78.0,1-exp(-15*delta))
	eye.fov = zoom+view.push*22
	kick = move_toward(kick,0,delta*.32)
	bloom = move_toward(bloom,0,delta*1.9)
	mark_left = maxf(0,mark_left-delta)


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
	vfx.clear()
	upgrades = data.mods
	for key in clips:
		clips[key] = int(data.clips[key])
	game.rounds = clips[game.weapon.id]
	equip(clips.keys().find(id))
	active = false
	aiming = false
	zoom = 78.0
	view.reset()
