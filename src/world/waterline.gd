extends RefCounted

# Trace the actual water level on the same triangles as the terrain. These
# seasonal gravel bars stay with their parent bridge when the cell unloads.
const Stone = preload("res://world/sediment.gd")
const Plants = preload("res://world/dry_scrub.gd")
const Batch = preload("res://world/static_batch.gd")
var plants := Plants.new()
var rng := RandomNumberGenerator.new()
var groups := {}
var local_cache := {}
var relief
var water_y: float
var river: Vector3


func bed(x: float,z: float) -> float:
	return relief.grade(x,z,local_cache)


func add(kind: int,p: Vector3,scale_xyz: Vector3,tint: Color) -> void:
	if not groups.has(kind):
		var batch := Batch.new()
		batch.template = plants.mesh(kind-10) if kind>=10 else Stone.build(kind,true)
		groups[kind] = batch
	var turn := Basis(Vector3.UP,rng.randf()*TAU)
	groups[kind].add(Transform3D(turn.scaled_local(scale_xyz),p-river),tint)


func build(site,root: Node3D,point: Vector3) -> void:
	river = point
	relief = site.zone.relief
	water_y = point.y+relief.WATER_Y
	rng.seed = roundi(-point.z)*3331
	for pool: Vector2 in relief.pools(point):
		for i in int(pool.y*1.76):
			var x := point.x+pool.x+rng.randf_range(-pool.y,pool.y)
			if absf(x-point.x)<12.:
				continue
			var z: float = relief.channel(x,point)
			var sign_z := 1. if i%2 else -1.
			var bank := 0.
			while bank<32. and bed(x,z+bank*sign_z)<water_y+.04:
				bank += .82
			if bank<1.:
				continue
			var origin := Vector3(x,0.,z+sign_z*bank)
			if site.roads.any(func(road): return road.nearby(origin,3.)):
				continue
			var shoal := sin(x*.16+sign_z)*.53+sin(x*.039)*.34+rng.randf()*.39
			for j in rng.randi_range(5,12):
				var q := origin+Vector3(rng.randfn(0.,1.57),0.,sign_z*rng.randfn(1.26,1.88))
				q.y = bed(q.x,q.z)
				var h := q.y-water_y
				if h<-.29 or h>1.68:
					continue
				if shoal<.26 or h<.05 or j==0:
					var d := rng.randf_range(.096,.62)
					if j==0 and shoal<-.06:
						d *= 3.56
					var size := Vector3(d,d*rng.randf_range(.28,.71),d*.72)
					var pale := smoothstep(-.14,.41,h)*.49+.39
					add(rng.randi_range(0,4),q,size,Color(pale,.86,1.))
				else:
					var d := rng.randf_range(.37,1.18)
					add(11 if j%4 else 15,q,Vector3(d,d*1.37,d),Color(.71,.79,.62))
			if shoal>.86 and rng.randf()<.36:
				var p := origin+Vector3.BACK*sign_z*4.
				p.y = bed(p.x,p.z)
				add(rng.randi_range(12,14),p,Vector3.ONE*rng.randf_range(2.6,6.4),Color(.76,.75,.72))
	var shore := Node3D.new()
	shore.name = "Waterline"
	shore.position = point
	root.add_child(shore)
	for kind: int in groups:
		var mat := Stone.material() if kind<10 else Plants.material()
		groups[kind].publish(shore,"Bank%d"%kind,mat,450.)
