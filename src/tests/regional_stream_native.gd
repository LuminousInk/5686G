extends "res://tests/terrain_horizon_native.gd"

# Same isolated player entry as terrain_verge_native.gd. Stage only after
# the normal opening. Compare Terrain3D, Jolt and the two route triangles.
# A ray through an interior point also measures the engine's collision
# heightfield precision. Report the peak separately from the exact protected
# lattice check. This diagnostic applies to new rural surfaces only.
const MAX_VERTICAL_M := .025


func run() -> void:
	if not await launch():
		quit(1)
		return
	var total := 0
	var peak := 0.
	for row in preload("res://world/regional_relief.gd").WINDOWS:
		var q: Vector2 = row[0]
		var local: Vector3 = world.position+Vector3(q.x,world.relief.grade(q.x,q.y),q.y)
		await stage(local)
		var matches := 0
		for i in range(-3,4):
			for j in range(-3,4):
				var p := local+Vector3(i*8+2,0,j*8+5)
				var atlas: Vector3 = p-world.position
				var heights := floors(p)
				var route: float = world.relief.grade(atlas.x,atlas.z)
				if not heights.is_finite() or absf(heights.y-route)>.001:
					fail("streamed route "+str(p))
					quit(1)
					return
				p.y = heights.x
				var skipped := [game.player.get_rid(),game.car.get_rid()]
				var hit := {}
				# Rocks and trees can legitimately be the first surface.
				for attempt in 5:
					hit = game.ray(p+Vector3.UP*3,p-Vector3.UP*3,skipped)
					if hit.is_empty() or hit.collider==world.terrain:
						break
					print("FOREGROUND ",hit.collider.name)
					skipped.append(hit.rid)
				if hit.get("collider")==world.terrain and absf(hit.position.y-p.y)<MAX_VERTICAL_M:
					peak = maxf(peak,absf(hit.position.y-p.y))
					matches += 1
				else:
					print("MISMATCH ",p," ",hit.get("position"))
		print("REGIONAL_JOLT ",q," matches=",matches," resident=",world.terrain.tiles.size())
		if matches!=49 or world.terrain.tiles.size()>4 or world.terrain.cache.size()>12:
			fail("collision or tile count "+str(q))
			quit(1)
			return
		total += matches
	print("REGIONAL_STREAM_PASS hits=",total," max_vertical_m=",peak)
	quit()
