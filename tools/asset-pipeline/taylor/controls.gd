extends RefCounted

const Store = preload("res://world/taylor/store.gd")
const Stock = preload("res://world/taylor/stock.gd")
const Plat = preload("res://world/taylor/plat.gd")


static func verify(kit: String, resolver, expect: Callable) -> void:
	# Compare against the forecourt pipeline's actual selections. No changes
	# to models.json and no synthetic private receipt or mount table.
	var path := kit.path_join("../forecourts/models.json").simplify_path()
	var archive = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not archive is Dictionary:
		expect.call(false,"Missing original forecourt model selections")
		return
	for key in Store.MEMBERS:
		var id: String = resolver.references[Store.MEMBERS[key][0]].provider_id
		var member = archive.get(key)
		expect.call(Store.match_selection(key,id,member),"Wrong original fixture "+key)
		if member is Array and member.size()==3:
			for i in 3:
				var changed: Array = member.duplicate()
				changed[i] += 1
				expect.call(not Store.match_selection(key,id,changed),"Accepted a different fixture "+key)
	# Use two real, unrelated public imports to exercise both the single
	# surface and rigid grouping paths. Neither goes into the game world.
	for name in ["barrel","outrider"]:
		var sample: String = "res://first_watch/kit/"+name+".glb"
		expect.call(Plat.current_import(sample,FileAccess.get_sha256(sample))
			and not Plat.current_import(sample,Plat.SHA256[Plat.EMPTY]),"Source digest gate "+name)
		var checked := Stock.inspect(load(sample))
		if checked.is_empty():
			expect.call(false,"Missing public control "+name)
			continue
		expect.call(not Stock.fitted(checked,Plat.CABIN) and not Stock.fitted(checked,Plat.EMPTY)
			and Stock.upper_cover(checked)>0.,"Accepted unrelated geometry "+name)
		var body := Stock.body(checked,"Control")
		var faces: PackedVector3Array = body.get_node("VisualRoot").mesh.get_faces()
		var shape := body.get_node("ShellCollision").shape as ConcavePolygonShape3D
		expect.call(shape.backface_collision and shape.get_faces()==faces,"Different contact faces "+name)
		body.free()
		print("TAYLOR off-map ",name," parts=",checked.parts," materials=",checked.materials,
			" triangles=",checked.triangles)
	print("TAYLOR original fixture selections=",Store.MEMBERS.size())
