extends SceneTree
# Temple's street reflections cover the streets, never reach indoors or overlap a
# block, and are drawn again only when the light has really changed.
# godot --headless --path src -s res://tests/town_probes.gd
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print("PASS " if ok else "FAIL ",label)


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	await process_frame
	var town: Town = zone.get_node("Game").town
	check(town.has_node("Probes")==TownProbes.wanted(),"only where the renderer and the setting want them")
	var probes := TownProbes.new()
	town.add_child(probes)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	probes.lay(town,sun)
	var count := probes.get_child_count()
	print("VIS street_probes=%d" % count)
	check(count>=5 and count<=12,"a handful of them (%d)" % count)
	check(probes.get_children().all(func(probe): return probe.update_mode==ReflectionProbe.UPDATE_ONCE and probe.cull_mask==Visuals.BOUNCED and probe.ambient_mode==ReflectionProbe.AMBIENT_DISABLED),"each is drawn once, without people, and leaves the light alone")
	var bare := 0
	for street in town.plan.streets:
		if street.get("walk_only",false):
			continue
		for k in 11:
			var p := Vector2(street.from[0],street.from[1]).lerp(Vector2(street.to[0],street.to[1]),k/10.)
			var eye := Vector3(p.x,town.streets.height(p.x,p.y)+1.6,p.y)
			if not probes.get_children().any(func(probe): return AABB(probe.position-probe.size*.5,probe.size).has_point(eye)):
				bare += 1
	check(bare==0,"no gap along any street (%d)" % bare)
	var deep := 0
	for lot in town.plan.lots:
		var design: Dictionary = town.plan.designs[lot.design]
		var middle: Vector3 = town.get_node(String(lot.id)).transform*Vector3(0,1.5,-design.deep*town.plan.bay*.5)
		deep += int(probes.get_children().any(func(probe): return AABB(probe.position-probe.size*.5,probe.size).has_point(middle)))
	check(deep==0,"none reaches the middle of a building (%d)" % deep)
	var probe = probes.get_child(0)
	sun.light_energy = 1.0
	probe.note()
	check(not probe.stale(sun.global_basis.z,1.05),"a few minutes change nothing")
	check(probe.stale(sun.global_basis.z.rotated(Vector3.RIGHT,.2),1.0) and probe.stale(sun.global_basis.z,.3),"dusk does")
	var was: float = probe.max_distance
	probe.redraw()
	var then: float = probe.max_distance
	probe.redraw()
	check(then!=was and probe.max_distance!=then,"asking twice asks twice")
	print("TOWN_PROBES passed=",passed," failed=",failed)
	quit(1 if failed else 0)
