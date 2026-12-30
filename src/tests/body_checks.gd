extends RefCounted

# The player's body and what it touches: weight, crouch, steps, wounds, surfaces, walls between sounds and loose things.


static func run(game, check: Callable) -> void:
	var tree: SceneTree = game.get_tree()
	var player: FPSController = game.player
	var stance := player.transform
	var kept := [game.hp,game.rounds,game.ap,game.seat]
	var controls: Script = preload("res://gameplay/player_input.gd")
	var hands: Array = game.get_parent().find_children("*","Node",true,false).filter(func(node): return node.get_script()==controls)
	for node in hands:
		node.set_physics_process(false)
	await walk(game,check,tree,player)
	await low(check,tree,player)
	head(game,check)
	ground(check)
	wounds(game,check)
	marks(game,check)
	sound(game,check)
	await loose(game,check,tree)
	for node in hands:
		node.set_physics_process(true)
	player.move(Vector2.ZERO)
	player.velocity = Vector3.ZERO
	player.transform = stance
	game.hp = kept[0]
	game.rounds = kept[1]
	game.ap = kept[2]
	game.seat = kept[3]
	await tree.physics_frame


static func walk(game, check: Callable, tree: SceneTree, player: FPSController) -> void:
	player.position = Vector3(3,.003,15)
	player.rotation.y = 0
	player.velocity = Vector3.ZERO
	var falls := []
	var note := func(pace: float): falls.append(pace)
	player.footfall.connect(note)
	for i in 4:
		await tree.physics_frame
	var from := player.position
	player.move(Vector2(-1,0))
	for i in 60:
		await tree.physics_frame
	var gone := Vector2(player.position.x-from.x,player.position.z-from.z).length()
	var steps := falls.size()
	check.call(gone>3.5 and absf(steps-gone/FPSController.step_length(4.5))<=1.0,"boots land in step with the ground covered (%d in %.1f m)" % [steps,gone])
	var edge := player.position
	player.move(Vector2.ZERO)
	var ticks := 0
	while Vector2(player.velocity.x,player.velocity.z).length()>.01 and ticks<60:
		await tree.physics_frame
		ticks += 1
	var slid := edge.distance_to(player.position)
	check.call(ticks>=3 and ticks<=12 and slid>.05 and slid<.4,"a stop takes a step: %d ticks, %.0f mm" % [ticks,slid*1000])
	player.footfall.disconnect(note)


static func low(check: Callable, tree: SceneTree, player: FPSController) -> void:
	player.crouch(true)
	for i in 3:
		await tree.physics_frame
	var down: bool = player.crouched and is_equal_approx(player.capsule.height,FPSController.LOW) and player.top_speed()==FPSController.CROUCH
	var lid := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new()
	slab.shape.size = Vector3(2,.1,2)
	lid.add_child(slab)
	player.get_parent().add_child(lid)
	lid.global_position = player.global_position+Vector3.UP*1.45
	await tree.physics_frame
	player.crouch(false)
	for i in 3:
		await tree.physics_frame
	var held := player.crouched
	lid.free()
	for i in 3:
		await tree.physics_frame
	check.call(down and held and not player.crouched and is_equal_approx(player.capsule.height,FPSController.TALL),"crouching lowers the body, and it waits for headroom to stand")


# A kerb is climbed at once by the body and over several frames by the eye. The setting stills all of it.
static func head(game, check: Callable) -> void:
	var before := GameSettings.value("motion")
	GameSettings.book.motion = 2
	var body := BodyFeel.new()
	body.watch(game.player)
	body.step(1/60.0,0)
	game.player.lifted.emit(.3)
	body.step(1/60.0,0)
	var late := body.lag.x
	for i in 60:
		body.step(1/60.0,0)
	var smooth: bool = absf(late)>.15 and absf(body.lag.x)<.005
	GameSettings.book.motion = 0
	game.player.landed.emit(6.0)
	body.step(1/60.0,0)
	body.step(1/60.0,0)
	check.call(smooth and body.shift.is_zero_approx() and is_zero_approx(body.roll),"the eye climbs a kerb smoothly, and head motion can be switched off")
	GameSettings.book.motion = before


static func ground(check: Callable) -> void:
	var yard := StaticBody3D.new()
	yard.name = "DepotYard"
	var line := YardSurfaces.lines[0]
	var on := Vector2(line[0]).lerp(line[1],.5)
	var beside: Vector2 = on+(line[1]-line[0]).normalized().orthogonal()*1.3
	var near := YardSurfaces.ground(yard,Vector3(beside.x,0,beside.y))
	var bay := deg_to_rad((YardSurfaces.bays.from+YardSurfaces.bays.to)*.5)
	var out: float = (YardSurfaces.bays.near+YardSurfaces.bays.far)*.5
	var shed := YardSurfaces.ground(yard,Vector3(sin(bay)*out,0,-cos(bay)*out))
	yard.name = "RoundhouseBays"
	var wall := YardSurfaces.ground(yard,Vector3.ZERO,Vector3.RIGHT)
	yard.name = "Roof"
	check.call(near=="ballast" and shed=="stone" and wall=="brick" and Feel.surface(yard)=="tin" and YardSurfaces.ground(null,Vector3.ZERO)=="dirt",
		"boots and rounds know ballast, concrete, brick, tin and dirt (%s %s %s)" % [near,shed,wall])
	yard.free()


static func wounds(game, check: Callable) -> void:
	game.shake.wounds.clear()
	game.shake.blow_side = Vector2.ZERO
	game.shake.trauma = 0
	game.damage(1)
	var quiet: bool = game.shake.trauma==0 and game.shake.wounds.is_empty()
	var right: Vector3 = game.player.global_position+game.player.global_basis.x*6
	game.hp = 100
	game.damage(20,right)
	game.hud.update_info(game)
	var way := wrapf(game.hud.art.wounds[0].x-game.hud.art.heading,-PI,PI)
	check.call(quiet and game.shake.trauma>.1 and game.shake.blow_side.y<0 and absf(way-PI/2)<.05,"a blow throws the head away and points back to where it came from")
	game.shake.wounds.clear()


static func marks(game, check: Callable) -> void:
	var fx: WeaponVfxPool = game.armory.vfx
	fx.clear()
	for i in WeaponVfxPool.HOLES+5:
		fx.hole("brick",Vector3(1,1,9),Vector3.BACK)
	var full: bool = fx.holes.multimesh.visible_instance_count==WeaponVfxPool.HOLES
	fx.clock += WeaponVfxPool.STAY+WeaponVfxPool.WEATHER+1
	for i in WeaponVfxPool.HOLES:
		fx.weather()
	var worn := is_zero_approx(fx.scars[9].left)
	var parts := fx.get_child_count()
	for i in WeaponVfxPool.CASES*2:
		fx.eject(Vector3(0,1,9),Vector3.RIGHT,0)
	for i in 180:
		for item in fx.cases:
			fx.tumble(item,1/60.0)
	var rest: bool = fx.cases.all(func(item): return item.still and item.left>10 and item.at.y<.05)
	check.call(full and worn and rest and fx.get_child_count()==parts,"marks fill, then weather away, and brass comes to rest and stays a while")
	fx.clear()


# Walls dull a sound, a crowd of one sound is thinned and the tails share their voices.
static func sound(game, check: Callable) -> void:
	var room: Acoustics = game.score.room
	var voice := AudioStreamPlayer3D.new()
	var shelter := room.shelter
	room.shelter = 0
	voice.bus = "SFX"
	room.place(voice,room.ear()+Vector3.UP*8)
	var clear: bool = voice.bus=="SFX"
	voice.bus = "SFX"
	room.place(voice,room.ear()+Vector3.DOWN*9)
	var behind: bool = voice.bus=="Behind" and voice.volume_db<0
	room.shelter = shelter
	voice.free()
	# A round past the ear cracks. One across the yard does not.
	var bank: SoundBank = game.score.bank
	var ear := room.ear()
	var heard: int = bank.counts.get("near.crack",0)
	room.whip(ear+Vector3(30,0,1),ear+Vector3(-30,0,1))
	room.whip(ear+Vector3(30,0,9),ear+Vector3(-30,0,9))
	check.call(bank.counts.get("near.crack",0)==heard+1,"a near miss cracks past the ear")
	var crowd := AudioServer.get_bus_index("Hall")>0 and AudioServer.get_bus_index("Air")>0 and room.tails.size()==Acoustics.TAILS
	check.call(clear and behind and crowd,"a sound with solid ground between is dulled, and one in the open is not")


# Loose things move for a round or a boot and never stand in the way of either.
static func loose(game, check: Callable, tree: SceneTree) -> void:
	var props: LooseProps = game.armory.get_node("LooseProps")
	if props.items.is_empty():
		return
	var item: Dictionary = props.items[0]
	var body: RigidBody3D = item.body
	var at := body.global_position
	var from := at+Vector3(0,.02,3)
	var hit: Dictionary = game.ray(from,at-Vector3(0,-.02,.4),[game.player.get_rid()])
	var open: bool = hit.is_empty() or hit.collider!=body
	props.pierce(from,at+Vector3(0,.02,-3))
	for i in 20:
		await tree.physics_frame
	check.call(open and body.global_position.distance_to(at)>.1,"a shot can is knocked away and never stops a round")
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.transform = item.home
