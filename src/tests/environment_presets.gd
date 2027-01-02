extends SceneTree
# godot --headless --path src -s res://tests/environment_presets.gd
# The preset "Claude" has the look's own sky, light, ground and time of day. The other two have the game's own, and what
# is modelled at a place or by the road stands there under all three.
const ROAD := preload("res://world/look/road.gdshader")
var passed := 0
var failed := 0
var zone
var game
var world
var look


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print("  " if ok else "FAIL ",what)


func settle() -> void:
	world.budget.travel = true
	for i in 9000:
		if not world.cities.busy() and not world.sectors.busy():
			break
		world.cities._process(.016)
		world.sectors._process(.016)
		OS.delay_msec(1)
	world.budget.travel = false


func tick(at: Vector3, n := 1) -> void:
	for i in n:
		await physics_frame
		world.look.update(at)


func stay(at: Vector3, ready: Callable, seconds := 40) -> void:
	var until := Time.get_ticks_msec()+seconds*1000
	while Time.get_ticks_msec()<until and not ready.call():
		await tick(at)


func pick(preset: int) -> void:
	GameSettings.change(game,"visual_preset",preset)


func land() -> float:
	var to: Variant = world.terrain.material.get("_shader_parameters").get("land")
	return to if to!=null else 0.


func area() -> Vector4:
	return world.terrain.material.get("_shader_parameters").gate_area


func tufts() -> Array:
	return look.tended.values().map(func(row): return row[0]).filter(func(part): return is_instance_valid(part) and part.name.begins_with("Prairie_"))


# The game's own sun, sky and lens, as they were before the look was ever shown.
func lens(day: Sky3D) -> Array:
	return [day.environment,day.camera_attributes,day.sun.light_color,day.sun.light_energy,day.sun.transform,day.is_processing(),day.tod.is_processing()]


func same(a: Array, b: Array) -> bool:
	for i in a.size():
		if a[i] is float and not is_equal_approx(a[i],b[i]) or a[i] is Color and not a[i].is_equal_approx(b[i]) or a[i] is Transform3D and not a[i].is_equal_approx(b[i]):
			return false
		if not (a[i] is float or a[i] is Color or a[i] is Transform3D) and a[i]!=b[i]:
			return false
	return true


# Storms blow over the home yard, which keeps its own light under both Claude presets.
func storms() -> void:
	var rig = zone.lighting
	var clear := func() -> Array: return [rig.sun.light_energy,rig.sun.light_color,rig.env.fog_density,rig.env.ambient_light_energy,rig.lamp.light_energy]
	check(not world.active and world.daylight==null and not look.bright,"at home the yard has its own light")
	var storm: Weather = game.storm
	for preset in [0,2]:
		pick(preset)
		await process_frame
		var was: Array = clear.call()
		var id: String = GameSettings.VISUAL_PRESETS[preset]
		check(storm.begin(30.) and storm.phase!=Weather.Phase.CALM,"a storm starts under "+id)
		storm.seek(35.)
		await process_frame
		await process_frame
		check(storm.phase==Weather.Phase.INSIDE and Weather.sight<1. and rig.env.fog_density>was[2],"inside it you can't see far")
		pick(2-preset)
		check(game.visual_preset==preset and GameSettings.visual_pending,"a preset picked in it waits")
		storm.settle(false)
		await process_frame
		await process_frame
		check(game.visual_preset==2-preset and not GameSettings.visual_pending and Weather.sight==1.,"and comes in when it is over")
		pick(preset)
		await process_frame
		check(same(clear.call(),was),"and the yard has the light it had")
	pick(0)
	# Driving out of one ends it, and the road is lit as ever.
	storm.begin(30.)
	storm.seek(35.)
	await process_frame
	world.activate()
	await process_frame
	await process_frame
	check(storm.phase==Weather.Phase.CALM and Weather.sight==1.,"a storm stays behind at the yard")
	storm.settle(false)


func run() -> void:
	check(GameSettings.VISUAL_PRESETS==["Claude","Hyperrealism","Claude classic"],"the two old choices keep their numbers, and the new one is last")
	check(int(GameSettings.value("visual_preset"))==0,"a new player starts on Claude")
	zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	await process_frame
	game = zone.get_node("Game")
	world = game.corridor
	look = world.look.country
	if is_instance_valid(game.front):
		game.front.level = 2
		game.front.tuned = true
	world.set_physics_process(false)
	await storms()
	var at := Vector3(6,0,-610)
	look.on = false
	game.player.position = at
	world.refresh(at)
	world.terrain.set_camera(root.get_camera_3d())
	settle()
	await tick(at,10)
	var day: Sky3D = world.daylight
	var own := lens(day)
	look.on = true

	# The open road.
	await stay(at,func(): return look.bright and look.ribbons.size()>4 and look.beds.size()>8 and look.turn>=1. and look.miles.size()>=world.chunks.size() and look.ahead.is_empty())
	check(look.bright and day.environment!=own[0] and land()==1. and not look.ribbons.is_empty() and not look.beds.is_empty(),"Claude: own sky, light, soil, asphalt and grass on the road")
	check(tufts().size()>0 and tufts().all(func(part): return not part.visible),"where its grass grows, the old tufts make way")
	var stands := [look.built.size(),is_instance_valid(look.verges)]

	pick(2)
	await tick(at,40)
	check(game.visual_preset==2 and GameSettings.text("visual_preset")=="Claude classic","Claude classic can be picked")
	check(not look.bright and same(lens(day),own),"and brings back the game's own sky, sun and lens, to the last number")
	check(land()==0. and area()==look.NOWHERE and look.ribbons.is_empty() and look.beds.is_empty() and tufts().all(func(part): return part.visible),"its own soil, asphalt and tufts too")
	check(world.cities.kit.material.shader!=preload("res://world/look/facade.gdshader"),"and the city walls made for its light")
	check(look.built.size()>=stands[0] and is_instance_valid(look.verges)==stands[1],"what is modelled by the road stays (%d stops)" % look.built.size())

	pick(0)
	await stay(at,func(): return look.bright and look.ribbons.size()>4 and look.beds.size()>8 and look.turn>=1.)
	check(look.bright and land()==1. and not look.ribbons.is_empty() and not look.beds.is_empty() and tufts().all(func(part): return not part.visible),"back on Claude, all of it returns")

	pick(1)
	await tick(at,40)
	if GameSettings.visual_available():
		check(game.visual_preset==1 and not look.bright and land()==0. and look.ribbons.is_empty() and look.beds.is_empty(),"Hyperrealism has none of it")
		pick(2)
		await tick(at,20)
		check(game.visual_preset==2 and not look.bright and same(lens(day),own),"and from there, Claude classic is the game's own picture")
		pick(0)
		await stay(at,func(): return look.bright and look.turn>=1. and look.ribbons.size()>4)
		check(look.bright and land()==1.,"and Claude comes back after both")
	else:
		check(game.visual_preset==0 and GameSettings.visual_unavailable,"Hyperrealism says so where it can't be drawn")

	# Night and morning.
	for row in [[23.,"moon"],[6.5,"dawn"],[18.,"dusk"]]:
		day.current_time = row[0]
		await tick(at,70)
		check(look.bright and world.look.by==row[1],"Claude has its own %s" % row[1])
	day.current_time = 23.
	await tick(at,40)
	pick(2)
	await tick(at,40)
	check(not look.bright and day.environment==own[0] and is_equal_approx(day.current_time,23.) and day.sun.light_energy<own[3],"at night Claude classic has the game's own night")
	day.current_time = 16.4
	await tick(at,70)
	pick(0)
	await stay(at,func(): return look.bright and world.look.by=="sun" and look.turn>=1.)

	# A place. Its pieces stand under every preset, and only the light and the ground go with the choice.
	var gate = world.look.places["stockyards"]
	var there := Vector3(gate.middle.x,0,gate.middle.y)
	game.player.position = there
	world.refresh(there)
	settle()
	await stay(there,func(): return gate.inside and gate.seen.has("held") and gate.bright and gate.soil!=null,60)
	check(gate.inside and gate.bright and is_instance_valid(gate.held) and gate.soil==world.terrain.material and area().z>0.,"at the Stockyards, Claude has its light, its ground and its pieces")
	var held = gate.held
	pick(2)
	await tick(there,40)
	check(gate.inside and not gate.bright and gate.held==held and held.visible,"Claude classic leaves every piece standing there")
	check(gate.soil==null and area()==look.NOWHERE and land()==0.,"on the game's own ground")
	pick(0)
	await stay(there,func(): return gate.bright and gate.soil!=null)
	check(gate.bright and gate.held==held and gate.soil==world.terrain.material and area().z>0.,"and back again")
	pick(2)
	await tick(there,20)
	game.player.position = at
	world.refresh(at)
	settle()
	await tick(at,60)
	check(not look.bright and land()==0. and area()==look.NOWHERE and look.ribbons.is_empty(),"driving away under Claude classic brings none of it")
	pick(0)
	print("ENVIRONMENT %d passed, %d failed" % [passed,failed])
	quit(1 if failed else 0)
