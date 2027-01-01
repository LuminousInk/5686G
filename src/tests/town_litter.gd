extends SceneTree
# Temple's litter is placed by rule: it lies on the ground, never in a wheel
# lane, a doorway or a building, and comes out the same every time.
# godot --headless --path src -s res://tests/town_litter.gd
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print("PASS " if ok else "FAIL ",label)


func lay(town: Town, sparse: bool) -> TownLitter:
	var litter := TownLitter.new()
	town.add_child(litter)
	litter.lay(town,sparse)
	return litter


func triangles(litter: TownLitter) -> int:
	var count := 0
	for view: MeshInstance3D in litter.get_children():
		count += view.mesh.surface_get_array_len(0)/3
	return count


# Distance from a street's middle line, or INF past its ends.
func off_centre(street: Dictionary, p: Vector2) -> float:
	var a := Vector2(street.from[0],street.from[1])
	var b := Vector2(street.to[0],street.to[1])
	var near := Geometry2D.get_closest_point_to_segment(p,a,b)
	return near.distance_to(p) if near.distance_to(a)>.01 and near.distance_to(b)>.01 else INF


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	await process_frame
	var town: Town = zone.get_node("Game").town
	check(town.has_node("Litter") and town.get_node("Litter").get_child_count()>0,"the world comes with its litter")
	var start := Time.get_ticks_usec()
	var full := lay(town,false)
	var took := (Time.get_ticks_usec()-start)/1000.
	var few := lay(town,true)
	var again := lay(town,false)
	check(full.rows==again.rows and full.rows==few.rows,"the same litter every time")
	var drawn := triangles(full)
	print("LITTER pieces=%d cells=%d triangles=%d built_ms=%.1f phone_triangles=%d" % [full.rows.size(),full.get_child_count(),drawn,took,triangles(few)])
	check(full.rows.size()>1500 and full.rows.size()<5000,"enough to notice, not enough to matter")
	check(full.get_child_count()<=48 and drawn<80000,"one draw a cell and under 80,000 triangles in all")
	check(triangles(few)<drawn*.55,"phones get about half of it")
	check(few.get_children().all(func(view): return view.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and view.visibility_range_end<=30),"phones draw it close by with no shadow")
	check(full.find_children("*","CollisionObject3D",true,false).is_empty(),"nothing to trip on")
	var lanes := 0
	var inside := 0
	var doors := 0
	var floating := 0
	var kinds := {}
	for row in full.rows:
		var at: Vector3 = row[1].origin
		var p := Vector2(at.x,at.z)
		kinds[row[0]] = true
		if town.plan.streets.any(func(street): return not street.get("walk_only",false) and off_centre(street,p)<street.half-1.6):
			lanes += 1
		if full.blocked(p):
			inside += 1
		if absf(at.y-full.surface(p))>.03:
			floating += 1
		for lot in town.plan.lots:
			var design: Dictionary = town.plan.designs[lot.design]
			var local: Vector3 = town.get_node(String(lot.id)).transform.affine_inverse()*Vector3(at.x,0,at.z)
			if local.z<0 or local.z>1.2:
				continue
			for k in int(design.bays):
				var middle: float = (k+.5)*town.plan.bay-design.bays*town.plan.bay*.5
				var shut: bool = town.plan.boarded.any(func(pair): return town.plan.lots[int(pair[0])]==lot and int(pair[1])==k)
				if String(design.front[0][k]).begins_with("entry") and not shut and absf(local.x-middle)<TownLitter.DOOR-.01:
					doors += 1
	check(lanes==0,"wheel lanes are clear (%d)" % lanes)
	check(inside==0,"nothing inside a building, car or container (%d)" % inside)
	check(doors==0,"open doorways are clear (%d)" % doors)
	check(floating==0,"every piece lies on its ground (%d)" % floating)
	check(kinds.size()==full_kit(),"every shape is used "+str(kinds.keys()))
	# A solid seen from outside must face outward.
	var kit := LitterKit.new()
	for id in ["brick","can","rubble"]:
		var form: Array = kit.shapes[id]
		var middle := Vector3.ZERO
		for v in form[0]:
			middle += v/form[0].size()
		var wrong := 0
		for i in form[0].size():
			wrong += int((form[0][i]-middle).dot(form[1][i])<0)
		check(wrong==0,"%s faces outward (%d wrong)" % [id,wrong])
	print("TOWN_LITTER passed=",passed," failed=",failed)
	quit(1 if failed else 0)


func full_kit() -> int:
	return LitterKit.new().shapes.size()
