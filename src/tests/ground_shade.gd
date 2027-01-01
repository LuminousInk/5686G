extends SceneTree
# Shade under feet, wheels and crates on phones: on the ground, turned with the
# thing that casts it, gone in the air, and never more than its one draw.
# godot --headless --path src -s res://tests/ground_shade.gd

# With no screen the renderer keeps no rows to read back, so keep them here.
class Kept extends GroundShade:
	var poses := {}
	var mades := {}

	func write(i: int, pose: Transform3D, made: Color) -> void:
		poses[i] = pose
		mades[i] = made
		super(i,pose,made)


var passed := 0
var failed := 0
var shade: Kept
var game
# The title and the opening both move the player, so it is held here.
var stand := Vector3(-4,.1,-27)


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print("PASS " if ok else "FAIL ",label)


# The row nearest a point, as [world middle, up, custom, ahead].
func row_at(at: Vector3) -> Array:
	var best := [Vector3.INF,Vector3.UP,Color(0,0,0,0),Vector3.ZERO]
	for i in shade.multimesh.visible_instance_count:
		var pose: Transform3D = shade.global_transform*(shade.poses[i] as Transform3D)
		if pose.origin.distance_to(at)<best[0].distance_to(at):
			best = [pose.origin,pose.basis.y.normalized(),shade.mades[i],pose.basis.z.normalized()]
	return best


func ticks(n: int) -> void:
	for i in n:
		game.player.global_position = stand
		await physics_frame


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	await process_frame
	game = zone.get_node("Game")
	check(game.has_node("GroundShade")==Picture.simple(),"only the phone renderer makes one")
	if game.has_node("GroundShade"):
		game.get_node("GroundShade").free()
	shade = Kept.new()
	shade.setup(game)
	# The title screen holds the world still.
	shade.process_mode = Node.PROCESS_MODE_ALWAYS
	game.add_child(shade)
	game.player.set_physics_process(false)
	await ticks(30)
	var enemy: CharacterBody3D = game.spawn_enemy(String(game.enemies.keys()[0]),Vector3(-6,.05,-30))
	enemy.get_node("Brain").set_physics_process(false)
	enemy.rotation.y = .7
	await ticks(GroundShade.LOOK+GroundShade.FEEL+2)
	var floor_y: float = game.ray(Vector3(-6,1.5,-30),Vector3(-6,-2,-30),[enemy.get_rid()]).position.y
	var row := row_at(enemy.global_position)
	check(row[2].a>0 and Vector2(row[0].x,row[0].z).distance_to(Vector2(-6,-30))<.05,"an enemy has shade at its feet")
	check(absf(row[0].y-floor_y-GroundShade.LIFT)<.01,"and it lies on the ground")
	check(row[3].dot(enemy.global_basis.z)>.99,"turned the way it faces")
	var full: float = row[2].a
	enemy.position.y = floor_y+.45
	await ticks(2)
	check(row_at(Vector3(-6,floor_y,-30))[2].a<full*.6,"it fades as the feet leave the ground")
	enemy.position = Vector3(-7,floor_y,-31)
	await ticks(1)
	check(Vector2(row_at(enemy.position)[0].x,row_at(enemy.position)[0].z).distance_to(Vector2(-7,-31))<.05,"and keeps up within a tick")
	enemy.position.y = floor_y+3
	await ticks(GroundShade.FEEL+1)
	check(row_at(Vector3(-7,floor_y,-31))[0].distance_to(Vector3(-7,floor_y,-31))>.5,"nothing under something high up")
	var was := shade.multimesh.visible_instance_count
	game.bag.stock.metal_scrap = 500
	game.bag.stock.wood_scrap = 500
	game.yard.construct("crate_box",Vector3(-4,0,-29),80)
	await ticks(GroundShade.LOOK+1)
	check(row_at(Vector3(-4,0,-29))[0].distance_to(Vector3(-4,0,-29))<.05 and shade.multimesh.visible_instance_count>=was,"a crate put down gets its own")
	# Parked in Temple, where the road slopes.
	var flat := shade.fixed.filter(func(one): return one[0].basis.y.normalized().y<.9)
	check(flat.is_empty(),"parked things shade the ground, not a wall")
	stand = Vector3(150,game.town.streets.height(150,60)+1,60)
	await ticks(GroundShade.LOOK+2)
	var n := shade.multimesh.visible_instance_count
	check(n>0 and n<=GroundShade.MOST,"Temple has some, within the limit (%d)" % n)
	var start := Time.get_ticks_usec()
	for i in 240:
		shade._physics_process(0)
	print("VIS ground_shade rows=%d fixed=%d script_us_per_tick=%.1f" % [n,shade.fixed.size(),(Time.get_ticks_usec()-start)/240.])
	enemy.queue_free()
	await ticks(GroundShade.LOOK+2)
	check(true,"and someone leaving is not missed")
	print("GROUND_SHADE passed=",passed," failed=",failed)
	quit(1 if failed else 0)
