extends RefCounted

const Batch = preload("res://world/static_batch.gd")
const Auto = preload("res://world/salvage.gd")
const Plants = preload("res://world/dry_scrub.gd")
const Stone = preload("res://world/sediment.gd")
var batch := Batch.new()
var litter := {}
var wire := Vector3.INF
var tangent := Vector3.ZERO
var rng := RandomNumberGenerator.new()
var wreck := Auto.new()
var plants := Plants.new()
var lane
var scene: Node3D


func beam(a: Vector3,b: Vector3,width: float,height: float,color: String) -> void:
	var direction := a.direction_to(b)
	var up := Vector3.RIGHT if absf(direction.y)>.96 else Vector3.UP
	var axes := Basis.looking_at(direction,up)
	batch.add(Transform3D(axes.scaled_local(Vector3(width,height,a.distance_to(b))),(a+b)*.5),Color(color))


func ground(p: Vector3) -> Vector3:
	p.y = lane.terrain_profile.grade(p.x,p.z)
	return p


func section(road, parent: Node3D, cell: int, span: float) -> void:
	lane = road
	scene = parent
	rng.seed = 67781+cell*47291
	batch.template = BoxMesh.new()
	for metres in range(cell*int(span),(cell+1)*int(span),5):
		# Visibility is measured from the centre of a MultiMesh. Split
		# the 500 m road chunk so plants also render at its outer ends.
		if metres%100==0:
			publish_litter()
		if metres<20 or metres>13990:
			continue
		var p: Vector3 = road.at_north(metres)
		var end: Vector3 = road.at_north(metres+5)
		var forward := p.direction_to(end)
		var side := forward.cross(Vector3.UP).normalized()
		var skip: bool = p.distance_to(road.terrain_profile.depot)<160.
		for river: Vector3 in road.terrain_profile.crossings:
			skip = skip or absf(p.z-river.z)<100
		if skip:
			wire = Vector3.INF
			continue
		var edge: Vector3 = ground(p+side*9.)
		if metres%200<80:
			var cap := edge+Vector3.UP*(.7+.09*sin(metres))
			var last := ground(end+side*9.)+Vector3.UP*(.7+.09*sin(metres+5))
			beam(edge-Vector3.UP*.35,cap,.1,.1,"695447")
			beam(cap,last,.12,.24,"807870")
			beam(cap+side*.075,last+side*.075,.059,.052,"483627")
			beam(cap-side*.075,last-side*.075,.048,.062,"978270")
		elif metres%200==105:
			beam(edge,edge+Vector3.UP*1.6,.07,.07,"966341")
			beam(edge+Vector3.UP*1.4-side*.24,edge+Vector3.UP*1.4+side*.24,.08,.53,"466048")
		elif metres%200==130:
			beam(edge+Vector3.UP*.25,edge+Vector3.UP*.25+forward*3.,.69,.58,"867d70")
			beam(edge+Vector3.UP*.61,edge+Vector3.UP*.61+forward*3.,.32,.35,"a69b87")
		if metres%50==0:
			telephone(p,side,forward,metres)
		if metres==5670 or rng.randf()<.018:
			pileup(p,side,forward,metres)
		if rng.randf()<.76:
			groundcover(p,side,forward)
		if metres%375==260:
			fence(p,side,forward)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .81
	batch.publish(parent,"Roadside",mat,740.)
	publish_litter()


func publish_litter() -> void:
	for id: int in litter:
		litter[id].publish(scene,"Shoulder%d"%id,Plants.material() if id>=5 else Stone.material(),154.)
	litter.clear()


func telephone(p: Vector3,side: Vector3,forward: Vector3,metres: int) -> void:
	var base := ground(p-side*16.)-Vector3.UP*.55
	var top := base+Vector3.UP*9.5+side*(.8*sin(metres)+.44)+forward*.37
	var crown := top-Vector3.UP*.44
	beam(base,top,.205,.21,"593926")
	beam(top-Vector3.UP*.32,top+Vector3.UP*.065,.22,.22,"44342c")
	beam(crown-side*1.74,crown+side*1.74,.18,.18,"654537")
	var last_top := wire
	var wire_step := metres/50
	for s in [-1.,1.]:
		beam(crown+side*.99*s,crown-Vector3.UP*.98,.09,.072,"4c4138")
		for i in 2:
			var peg: Vector3 = crown+side*s*(1.46-i*.88)
			beam(peg,peg+Vector3.UP*.35,.055,.056,"44302d")
			beam(peg+Vector3.UP*.176,peg+Vector3.UP*.269,.153,.145,"788779")
			beam(peg+Vector3.UP*.31,peg+Vector3.UP*.353,.135,.12,"ada486")
			if not wire.is_finite() or i==1 and (s>0 or wire_step%9==0):
				continue
			var a: Vector3 = last_top+tangent*s*(1.46-i*.88)
			var b: Vector3 = peg+Vector3.UP*.288
			var last := a
			var depth: float = 6.5+1.18*s+i*3.+1.65*sin(metres*.12)
			for j in range(1,13):
				var t := j/12.
				var next := a.lerp(b,t)-Vector3.UP*(depth*t*(1.-t))
				beam(last,next,.029,.029,"221c1b")
				last = next
	tangent = side
	wire = crown+Vector3.UP*.288
	if wire_step%4==1:
		beam(top-side*.36-Vector3.UP*2.6,top-side*.36-Vector3.UP*1.51,.62,.57,"55554d")
		beam(top-Vector3.UP*2.53,top-side*.73-Vector3.UP*2.53,.23,.09,"3d302b")


func pileup(p: Vector3,side: Vector3,forward: Vector3,metres: int) -> void:
	var group := rng.randi_range(1,3) if metres!=5670 else 3
	for i in group:
		var v := -1. if i!=1 else 1.
		var inset := 11.5 if i==0 else rng.randf_range(12.,16.)
		var at := ground(p+side*v*inset+forward*i*8.34)
		if lane.nearby(at,.7) or reserved(at):
			continue
		var dir := forward.rotated(Vector3.UP,.16 if i==0 else rng.randf_range(-1.2,2.8))
		var flank := dir.cross(Vector3.UP).normalized()*.92
		var across := ground(at-flank).direction_to(ground(at+flank))
		dir = ground(at-dir*1.49).direction_to(ground(at+dir*1.49))
		var road_up := across.cross(dir).normalized()
		var id: int = [0,5,3][i] if metres==5670 else rng.randi_range(0,11)
		wreck.add(scene,at-Vector3.UP*.011,dir,id,road_up)
		# Windblown mats pile up against the body, sheltering the lee verge.
		for j in 5:
			groundcover(at-side*v*10.3+forward*rng.randf_range(-2.5,2.5),side,forward)
		for j in 4:
			var start := at+dir*rng.randf_range(-1.7,1.7)+side*v*rng.randf_range(1.2,3.2)
			var b := ground(start+forward*rng.randf_range(.32,1.7))
			beam(ground(start)+Vector3.UP*.04,b+Vector3.UP*.049,.33,.077,"592e20")


func fence(p: Vector3,side: Vector3,forward: Vector3) -> void:
	var v := -1. if rng.randf()<.5 else 1.
	var origin := p+side*v*rng.randf_range(19.5,27.)
	var prev := Vector3.INF
	for j in rng.randi_range(6,15):
		var foot := ground(origin+forward*3.15*j)
		if lane.nearby(foot,3.):
			break
		var tall := rng.randf_range(1.07,1.99)
		var angle := side*rng.randf_range(-.6,.44)
		var cap := foot+Vector3.UP*tall+angle
		beam(foot-Vector3.UP*.28,cap,.12,.147,"4d362a")
		if prev.is_finite() and rng.randf()>.16:
			beam(prev,cap,.099,.22,"796049")
			beam(prev-Vector3.UP*.51,cap-Vector3.UP*.51,.071,.142,"674632")
		prev = cap-Vector3.UP*.24


func groundcover(p: Vector3,side: Vector3,forward: Vector3) -> void:
	var v := -1. if rng.randf()<.51 else 1.
	var patch := p+side*v*rng.randf_range(9.4,15.5)
	for j in rng.randi_range(7,21):
		var at := ground(patch+forward*rng.randfn(0.,2.6)+side*rng.randf_range(-1.21,2.81)*v)
		if lane.nearby(at,-1.88):
			continue
		var id: int = rng.randi_range(0,3) if j<6 else [11,12,12,13,14,15][rng.randi_range(0,5)]
		if not litter.has(id):
			litter[id] = Batch.new()
			litter[id].template = Stone.build(id,true) if id<5 else plants.mesh(id-5)
		var r := rng.randf_range(.054,.34) if j<6 else rng.randf_range(.36,1.29)
		var scale_xyz := Vector3(r,r*rng.randf_range(.38,1.),r)
		var axis := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(scale_xyz)
		var tint := Color(.79,.71,.61) if j<6 else Color.WHITE*rng.randf_range(.61,1.05)
		if not preload("res://world/population/wheel_roads.gd").swept(at-lane.terrain_profile.depot):
			litter[id].add(Transform3D(axis,at),tint)


func reserved(at: Vector3) -> bool:
	var corridor = lane.get_parent()
	if corridor.scenery.reserved(at,3.):
		return true
	for other in corridor.roads:
		if other!=lane and other.nearby(at,3.):
			return true
	return false
