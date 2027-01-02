extends SceneTree
# Worn corners: every flat face of a building must tell the paint its true size,
# and city kits only wear corners on pieces cut from a box.
# godot --headless --path src -s res://tests/edge_wear.gd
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
	var plots = zone.get_node("Game").plots
	var wrong := []
	var flat := 0
	var all := 0
	var bytes := 0
	for spec in plots.plan.buildings:
		if spec.size=="wall":
			continue
		var made: Dictionary = BuildSite.plan(spec,plots.plan.factions[spec.faction],3)
		for mesh: ArrayMesh in made.meshes.values():
			for i in mesh.get_surface_count():
				var data := mesh.surface_get_arrays(i)
				var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
				var spots: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
				var rim: PackedFloat32Array = data[Mesh.ARRAY_CUSTOM0]
				all += uv.size()
				bytes += rim.size()*4
				if rim.size()!=uv.size()*2:
					wrong.append("%s has %d sizes for %d corners" % [spec.id,rim.size(),uv.size()])
					continue
				if mesh.surface_get_material(i)!=BuildSite.coat("solid",spec.faction,{}):
					continue
				var k := 0
				while k<uv.size():
					var wide := rim[k*2]
					if wide<=0:
						k += 1
						continue
					flat += 4
					var high := rim[k*2+1]
					# First corner at 0, the third at the full size, and the face really is that big.
					if uv[k]!=Vector2.ZERO or not uv[k+2].is_equal_approx(Vector2(wide,high)) or absf(spots[k].distance_to(spots[k+1])-wide)>.01 or absf(spots[k+1].distance_to(spots[k+2])-high)>.01:
						wrong.append("%s corner %d says %.2f by %.2f" % [spec.id,k,wide,high])
					k += 4
	print("VIS edge_wear corners=%d on_flat_faces=%d extra_bytes=%d" % [all,flat,bytes])
	check(wrong.is_empty(),"every flat face knows its size %s" % [wrong.slice(0,6)])
	check(flat>all*.3,"and much of a building is flat faces")
	var poles := BuildState.scaffold(AABB(Vector3(-2,0,-2),Vector3(4,3,4)))
	check(poles.get_surface_count()>0 and poles.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0].size()==poles.surface_get_array_len(0)*2,"scaffolding keeps its sizes when it is merged")
	var kit = load("res://world/civic.gd").new()
	for style in ["stone","brick","enamel"]:
		check(kit.material(style).get_shader_parameter("boxed")==true and kit.template(style) is BoxMesh,"%s is a box and wears at the corners" % style)
	for style in ["drum","round","roof"]:
		check(kit.material(style).get_shader_parameter("boxed")==false and not kit.template(style) is BoxMesh,"%s is round and does not" % style)
	print("EDGE_WEAR passed=",passed," failed=",failed)
	quit(1 if failed else 0)
