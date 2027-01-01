extends SceneTree
# Temple's stains, cracks and patches: on the surface they belong to, facing out of
# it, the same every time, and drawn by whichever way the renderer can.
# godot --headless --path src -s res://tests/town_marks.gd
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print("PASS " if ok else "FAIL ",label)


func lay(town: Town, sheets: bool, near := false) -> TownMarks:
	var marks := TownMarks.new()
	town.add_child(marks)
	marks.lay(town,sheets,near)
	return marks


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	await process_frame
	var town: Town = zone.get_node("Game").town
	check(town.has_node("Marks") and town.get_node("Marks").get_child_count()>0,"the world comes with its marks")
	var start := Time.get_ticks_usec()
	var full := lay(town,false)
	var took := (Time.get_ticks_usec()-start)/1000.
	start = Time.get_ticks_usec()
	var phone := lay(town,true)
	var draped := (Time.get_ticks_usec()-start)/1000.
	check(full.rows==lay(town,false).rows and full.rows==phone.rows,"the same marks every time")
	var kinds := {}
	var nearest := 0
	for row in full.rows:
		kinds[row[0]] = kinds.get(row[0],0)+1
		nearest = maxi(nearest,full.rows.filter(func(other): return other[1].origin.distance_to(row[1].origin)<38).size())
	var triangles := 0
	for view: MeshInstance3D in phone.get_children():
		triangles += view.mesh.surface_get_array_index_len(0)/3
	print("VIS marks=%d %s in_reach=%d built_ms=%.1f phone_draws=%d phone_triangles=%d phone_ms=%.1f" % [full.rows.size(),kinds,nearest,took,phone.get_child_count(),triangles,draped])
	check(kinds.size()==6,"every kind is used")
	check(full.get_children().all(func(mark): return mark is Decal),"the desktop projects them")
	# The renderer allows 512 lights, probes and decals in view together.
	check(nearest<160,"far fewer in reach than the renderer's limit (%d)" % nearest)
	check(phone.get_children().all(func(view): return view is MeshInstance3D),"phones never get a decal, which they cannot draw")
	check(phone.get_child_count()<=40 and triangles<6000,"and their sheets stay cheap")
	var off := 0
	var steep := 0
	var kerbs := 0
	var loose := 0
	for row in full.rows:
		var at: Vector3 = row[1].origin
		var up: Vector3 = row[1].basis.y
		if absf(row[1].basis.determinant()-1)>.001:
			steep += 1
		if row[0] in TownMarks.GROUND:
			off += int(absf(at.y-town.streets.height(at.x,at.z)-town.lift([at.x,at.z]))>.01)
			steep += int(up.y<.95)
			for x in [-.3,.3]:
				for z in [-.3,.3]:
					var q: Vector3 = row[1]*Vector3(x*row[2].x,0,z*row[2].y)
					kerbs += int(absf(town.lift([q.x,q.z])-town.lift([at.x,at.z]))>.01)
		else:
			steep += int(absf(up.y)>.01 or row[1].basis.z.y>-.99)
			# It sits on the face of a lot, looking away from the middle of it.
			var held: bool = town.plan.lots.any(func(lot):
				var design: Dictionary = town.plan.designs[lot.design]
				var local: Transform3D = town.get_node(String(lot.id)).transform.affine_inverse()*row[1]
				var half: float = design.bays*town.plan.bay*.5
				var front := absf(local.origin.z)<.02 and absf(local.origin.x)<half and local.basis.y.z>.99
				var side := absf(absf(local.origin.x)-half)<.02 and local.origin.z<0 and local.basis.y.x*signf(local.origin.x)>.99
				return front or side)
			loose += int(not held)
	check(off==0,"ground marks lie on the ground (%d)" % off)
	check(steep==0,"every mark faces out of its surface, right way up (%d)" % steep)
	check(kerbs==0,"none is folded over a kerb (%d)" % kerbs)
	check(loose==0,"wall marks are on a wall (%d)" % loose)
	# A sheet must face the sky, or a phone would cull it.
	var under := 0
	for view: MeshInstance3D in phone.get_children():
		var data := view.mesh.surface_get_arrays(0)
		var spots: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		for i in range(0,order.size(),3):
			under += int((spots[order[i+2]]-spots[order[i]]).cross(spots[order[i+1]]-spots[order[i]]).y<=0)
	check(under==0,"sheets face the sky (%d)" % under)
	for kind in kinds:
		for map in ["color","normal","orm"] if kind in TownMarks.GROUND else ["color"]:
			var picture := load(TownMarks.PICTURES % [kind,map]) as Texture2D
			check(picture!=null and picture.get_width()==256,"%s %s is there" % [kind,map])
	print("TOWN_MARKS passed=",passed," failed=",failed)
	quit(1 if failed else 0)
