extends RefCounted

# Fire through the real armory at four temporary collision panels. Placement
# is in a clear strip so a shell can rebound off the ground beside the player.
func panel(name: String, at: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.name = name
	wall.position = at
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.,2.5,.11)
	collision.shape = shape
	wall.add_child(collision)
	return wall


func test(case) -> void:
	var game = case.game
	var player: FPSController = game.player
	var arm = game.armory
	var pool: WeaponVfxPool = arm.vfx
	var sky = case.sky
	var particles = sky.impacts
	var before := JSON.stringify(game.saves.snapshot())
	player.position = Vector3(4,.02,11)
	player.rotation.y = 0.
	player.camera.rotation.x = 0.
	player.velocity = Vector3.ZERO
	arm.equip(0)
	await case.hold(30)
	pool.clear()
	var turns: int = particles.caroms
	var landed: int = particles.landings
	var seen: int = particles.strikes
	for kind in ["metal","stone","wood","dirt"]:
		var body := panel("sand" if kind=="dirt" else kind,Vector3(4,1.44,7.8))
		game.get_parent().add_child(body)
		await case.hold(3)
		var count := pool.holes.multimesh.visible_instance_count
		var rounds: int = game.rounds
		if case.check(game.aim(5.)==body and game.shoot(),"live hit on "+kind):
			case.check(pool.holes.multimesh.visible_instance_count==count+1 and game.rounds==rounds-1,
				"one contact and one expenditure on "+kind)
			case.check(particles.active>0 and particles.active<=particles.LIMIT,"live scatter on "+kind)
			case.check(not game.shoot() and game.rounds==rounds-1,"no second shot inside the same tick")
			await case.hold(2)
			case.check(arm.view.shot.ribbon.visible and arm.view.shot.flash.light_energy>0.,
				"short beam survives the first frame")
		await case.hold(35)
		body.queue_free()
		await case.hold(6)
	case.check(particles.strikes==seen+4 and particles.caroms>turns and particles.landings>landed,
		"four different materials scatter, bounce, then settle")
	case.check(not arm.view.shot.ribbon.visible and not arm.view.shot.flare.visible,"flash clears completely")
	player.camera.rotation.x = 1.24
	await case.hold(5)
	if case.check(not game.aim(90.) and game.shoot(),"clear shot above the yard"):
		await case.hold(2)
		case.check(not arm.view.shot.burst.visible and arm.view.shot.bounce.light_energy==0.,
			"clear sky produces no hit or impact flare")
	player.camera.rotation.x = -.64
	arm.equip(1)
	game.rounds = 3
	await case.hold(32)
	if case.check(game.shoot(),"kinetic case ejected"):
		var item: Dictionary = pool.cases[0]
		case.check(item.left>0. and not item.rest and item.node.visible,"free brass in flight")
		await case.hold(140)
		var at: Vector3 = item.node.global_position
		var floor_hit: Dictionary = game.ray(at+Vector3.UP*.075,at+Vector3.DOWN*.085,[player.get_rid()])
		case.check(item.rest and item.rang and floor_hit and absf(floor_hit.position.y-at.y)<.016,
			"case rings on collision and rests on the real landing plane")
	var splash: int = particles.sprays
	sky.wetness = 1.
	player.camera.rotation.x = -.83
	if case.check(game.shoot(),"live round toward rain-wet ground"):
		await case.hold(12)
		case.check(particles.sprays>splash,"wet ground throws liquid with the grit")
	case.check(game.saves.restore(before),"rollback four-material test")
	await case.hold(5)
	case.check(particles.active==0 and not particles.visible and pool.holes.multimesh.visible_instance_count==0
		and pool.cases.all(func(item):return not item.node.visible),"load clears moving and settled debris")
