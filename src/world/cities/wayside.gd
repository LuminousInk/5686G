extends RefCounted

# Road shoulders from the same survey as the street mask. Coordinates are
# depot-relative x and z, followed by yaw. Each span carries its own wire.
const Parts = preload("res://world/cities/city_parts.gd")
const Stone = preload("res://world/sediment.gd")
const MESA := Vector3(-2997.,0.,-3627.)
const SPANS := [
	# San Antone
	Vector3(-890.66,7186.98,-1.70335),Vector3(-977.9,7237.26,1.6065),
	Vector3(-871.53,7108.02,-2.06075),Vector3(-1340.09,6826.46,-2.24554),
	Vector3(-810.6,7442.0,-1.5708),
	# New Austin
	Vector3(-79.43,3368.14,2.87763),Vector3(273.79,3330.63,-1.13417),
	Vector3(-114.12,3178.48,-1.63592),Vector3(293.03,3737.38,2.56159),
	Vector3(42.1,3514.58,-1.85553),Vector3(-240.46,3132.39,-1.96466),
	# Dallas and Fort Worth
	Vector3(-2584.62,-5773.31,1.10715),Vector3(-2688.2,-5842.92,1.97569),
	Vector3(-1457.32,-6209.93,-2.84309),Vector3(-1003.55,-6350.74,-2.57828),
	Vector3(-1013.26,-6449.06,-1.14417),Vector3(-2510.87,-6009.75,1.9513),
	Vector3(-1329.39,-6483.83,-2.16922),
	# Waco
	Vector3(-147.99,-2041.83,2.69849),Vector3(-36.07,-2070.59,-1.76566),
	Vector3(35.94,-2098.71,1.04455),Vector3(-381.11,-2011.5,-0.7979),
	Vector3(-159.95,-1957.76,1.11198)]


static func reserve(at: Vector3,radius: float) -> bool:
	var d := at-MESA
	return absf(d.x+6.)<22.+radius and absf(d.z)<28.+radius and Parts.records.has("bluff")


static func build(tile: Node3D,survey) -> void:
	if not Parts.ready():
		return
	var origin := tile.position
	var bounds := Rect2(origin.x,origin.z,survey.SIZE,survey.SIZE)
	var frame := StaticBody3D.new()
	var job := {"body":frame,"parts":{}}
	for lane: Vector3 in SPANS:
		if not bounds.has_point(Vector2(lane.x,lane.y)):
			continue
		var centre := Vector3(lane.x,0.,lane.y)
		var spin := Basis(Vector3.UP,lane.z)
		var rise: float = survey.grade(centre+spin.x*21.41)-survey.grade(centre-spin.x*21.69)
		spin = spin*Basis(Vector3.BACK,atan(rise/43.1))
		# The original leaning pole and four flared footings have different
		# depths. Sink each foot just beneath the asphalt before publishing.
		var level := INF
		for pair: Vector2 in [Vector2(-21.69,.72),Vector2(-8.06,.63),Vector2(-5.54,.62),
			Vector2(6.02,.72),Vector2(9.5,0.),Vector2(21.41,.72)]:
			var foot := spin*Vector3(pair.x,pair.y,-.57)
			level = minf(level,survey.grade(centre+foot)-foot.y)
		centre.y = level-.118
		Parts.add(job,"feeder",Transform3D(spin,centre-origin),Color(.73,.66,.61),true)
	if bounds.has_point(Vector2(MESA.x,MESA.z)) and Parts.acquire("bluff"):
		refuge(job,survey,origin)
	if job.parts.is_empty():
		frame.free()
		return
	frame.name = "PowerAndShelter"
	tile.add_child(frame)
	Parts.publish(job)


static func refuge(job: Dictionary,survey,origin: Vector3) -> void:
	# The recovered cutaway has an open back. Key its gallery into a wall
	# of bedded rock, exposing the lift and ramps to the east.
	var foot := MESA-origin
	foot.y = survey.grade(MESA+Vector3.RIGHT*9.)-2.42
	var pose := Transform3D(Basis.from_scale(Vector3.ONE*22.65),foot)
	Parts.add(job,"bluff",pose,Color(.835,.773,.702),true)
	var bank: StaticBody3D = job.body
	var faces := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 197111
	for spec: Array in [
			[Vector3(-16.4,21.3,0),Vector3(24.3,23.,49.7)],
			[Vector3(-13.6,13.4,-21.3),Vector3(22.1,17.8,13.2)],
			[Vector3(-10.8,18.3,21.3),Vector3(18.7,21.,14.)],
			[Vector3(-19.7,24.4,-7.2),Vector3(18.7,26.,19.75)]]:
		var cliff := MeshInstance3D.new()
		cliff.position = foot+spec[0]
		cliff.mesh = Stone.table(spec[1],rng,3)
		cliff.visibility_range_end = 1010.
		bank.add_child(cliff)
		faces.append_array(cliff.transform*cliff.mesh.get_faces())
	Stone.shell(bank,faces)
	for i in 14:
		var side := -1. if i%2 else 1.
		var at := MESA+Vector3(rng.randf_range(-17.,3.),0,side*rng.randf_range(23.,31.))
		at.y = survey.grade(at)-1.1
		var span := Vector3(rng.randf_range(3.,7.),rng.randf_range(5.,14.),rng.randf_range(2.,5.))
		survey.add(i%7,at,span,Color.WHITE,rng.randf_range(-.21,.21),true)
	apron(job,survey,origin,rng)
	hoist(bank,survey,origin,foot)


static func apron(job: Dictionary,survey,origin: Vector3,rng: RandomNumberGenerator) -> void:
	# Bank the exposed spoil tip, leaving a four-metre walk up to the lift.
	for i in 31:
		var side := -1. if i%2 else 1.
		var at := MESA+Vector3(rng.randf_range(2.9,12.4),0,side*rng.randf_range(7.,25.))
		at.y = survey.grade(at)-.2
		var wide := rng.randf_range(1.35,3.43)
		var tall := rng.randf_range(.83,2.73)
		if side<0 and at.x-MESA.x<10:
			tall += 1.55
		survey.add(i%7,at,Vector3(wide,tall,wide*.94),Color(.77,.36,.83),rng.randf_range(-.5,.5),true)
	for i in 198:
		var offset := Vector3(rng.randf_range(8.,32.),0,rng.randf_range(-25.,25.))
		if absf(offset.z)<2.36 or (offset.x>18. and rng.randf()<.69):
			continue
		var at := MESA+offset
		at.y = survey.grade(at)
		var size := rng.randf_range(.18,.68)
		var yaw := rng.randf_range(-PI,PI)
		if i%4==0:
			survey.add(21 if i%8 else 25,at,Vector3.ONE*size*1.61,Color(.71,.69,.64),yaw)
		else:
			survey.add(7+i%3,at,Vector3(size,size*.63,size*.77),Color(.79,.22,.86),yaw)
	for piece: Array in [["stockade",15.,5.9,.92,1.37],["barrels",14.2,3.6,1.,.43],
		["cistern",11.,3.8,1.31,.38],["oil_drums",15.,-6.3,.028,.27],
		["pallets",16.,-7.61,.026,.06],["outfitter",16.,6.8,.0089,.25],
		["junction",15.8,10.2,1.,.82],["sheet",14.2,8.1,.86,1.02]]:
		var at := MESA+Vector3(piece[1],0,piece[2])
		at.y = survey.grade(at)-.14
		var pose := Basis(Vector3.UP,piece[4]).scaled_local(Vector3.ONE*piece[3])
		Parts.add(job,piece[0],Transform3D(pose,at-origin),Color(.75,.68,.59),piece[0]=="cistern")


static func hoist(bank: StaticBody3D,survey,origin: Vector3,foot: Vector3) -> void:
	var kit = preload("res://world/civic.gd").new()
	var works = preload("res://world/worksites.gd").new()
	works.kit = kit
	var previous := Vector3.ZERO
	for offset: Vector3 in [Vector3(-1.5,22.,.41),Vector3(12.,9.1,-4.43),Vector3(22.,7.43,-12.4)]:
		var ground := MESA+offset
		ground.y = survey.grade(ground)-.37
		ground -= origin
		var top := ground+Vector3.UP*offset.y
		if previous==Vector3.ZERO:
			top = foot+offset
			ground = top-Vector3.UP*5.4
		else:
			works.cable(previous,top,1.46,.045)
			works.cable(previous+Vector3.FORWARD,top+Vector3.FORWARD,1.82,.032)
			works.cable(previous+Vector3.BACK,top+Vector3.BACK,1.93,.034)
		works.bar(ground,top+Vector3.UP*.68,.21,works.IRON,"drum")
		works.bar(top+Vector3.BACK*1.23,top-Vector3.BACK*1.23,.165,works.RUST)
		for i: int in [-1,0,1]:
			var bolt: Vector3 = top+Vector3.BACK*i
			works.bar(bolt,bolt+Vector3.UP*.21,.14,works.SEAL,"drum")
		previous = top
	kit.publish(bank,"lift",Vector3.ONE)
