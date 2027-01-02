extends "res://tests/terrain_horizon_native.gd"

# Exact peak for these 343 fixed probes at a1476c2e on Godot 4.6.3.
# Keep their coordinates independent of any later survey edits.
const BASE_PEAK := .0102691650390625
const HISTORIC := [Vector2(936,-11704),Vector2(1040,-11296),Vector2(912,-10648),
	Vector2(320,-5744),Vector2(304,-5264),Vector2(608,-2744),Vector2(448,-2440)]
var peak := 0.
var foreground := 0
var rays := 0


func probe(p: Vector3, limit: float) -> bool:
	var atlas: Vector3 = p-world.position
	var heights := floors(p)
	var route: float = world.relief.grade(atlas.x,atlas.z)
	if not heights.is_finite() or absf(heights.y-route)>.001:
		return fail("streamed route "+str(p))
	p.y = heights.x
	var skipped := [game.player.get_rid(),game.car.get_rid()]
	# Report foreground contacts separately. Every query must still
	# reach the terrain itself and agree with the NW-SE triangle.
	for attempt in 5:
		var hit: Dictionary = game.ray(p+Vector3.UP*3,p-Vector3.UP*3,skipped)
		if hit.is_empty():
			break
		if hit.collider==world.terrain:
			var error := absf(hit.position.y-p.y)
			peak = maxf(peak,error)
			rays += 1
			return error<=limit or fail("Jolt %s error %.9f" % [p,error])
		foreground += 1
		skipped.append(hit.rid)
	return fail("no terrain hit "+str(p))


func visit(q: Vector2) -> Vector3:
	var local: Vector3 = world.position+Vector3(q.x,world.relief.grade(q.x,q.y),q.y)
	await stage(local)
	return local


func verify() -> bool:
	if not await launch():
		return false
	for q in HISTORIC:
		var local := await visit(q)
		for i in range(-3,4):
			for j in range(-3,4):
				if not probe(local+Vector3(i*8+2,0,j*8+5),BASE_PEAK):
					return false
	print("HISTORIC hits=",rays," peak=",peak)
	if rays!=343 or world.terrain.collision.shape_size!=16 or world.terrain.vertex_spacing!=8:
		return fail("unexpected terrain collision grid")
	peak = 0.
	rays = 0
	for row in world.relief.pastures:
		var q: Vector2 = row[0]
		await visit(q)
		var cells := {}
		var box := Rect2(q-row[1],row[1]*2)
		for node: Vector2i in world.relief.regional:
			if box.has_point(Vector2(node)):
				for offset in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE]:
					cells[node-offset*8] = true
		if cells.is_empty() or world.terrain.tiles.size()>4 or world.terrain.cache.size()>12:
			return fail("empty region or tile budget "+str(q))
		for cell: Vector2i in cells:
			var p: Vector3 = world.position+Vector3(cell.x,0,cell.y)
			for offset in [Vector3(2,0,5),Vector3(5,0,2)]:
				if not probe(p+offset,.010):
					return false
		print("REGIONAL_JOLT ",q," cells=",cells.size()," resident=",world.terrain.tiles.size())
	print("EDITED hits=",rays," peak=",peak," foreground=",foreground)
	return true


func run() -> void:
	if not await verify():
		quit(1)
		return
	print("REGIONAL_STREAM_PASS")
	quit()
