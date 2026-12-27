extends RefCounted

var batch := preload("res://world/static_batch.gd").new()
var wire := Vector3.INF


func beam(a: Vector3,b: Vector3,width: float,height: float,color: String) -> void:
	var direction := a.direction_to(b)
	var up := Vector3.RIGHT if absf(direction.y)>.96 else Vector3.UP
	var axes := Basis.looking_at(direction,up)
	batch.add(Transform3D(axes.scaled_local(Vector3(width,height,a.distance_to(b))),(a+b)*.5),Color(color))


func section(road, parent: Node3D, cell: int, span: float) -> void:
	batch.template = BoxMesh.new()
	for metres in range(cell*int(span),(cell+1)*int(span),5):
		if metres<20 or metres>13990:
			continue
		var p: Vector3 = road.at_north(metres)
		var end: Vector3 = road.at_north(metres+5)
		var forward := p.direction_to(end)
		var side := forward.cross(Vector3.UP).normalized()
		if p.distance_to(road.terrain_profile.depot)<160.:
			wire = Vector3.INF
			continue
		var bridge := false
		for river in road.terrain_profile.crossings:
			if absf(p.z-river.z)<100:
				bridge = true
		if bridge:
			wire = Vector3.INF
			continue
		var edge: Vector3 = road.drape(p+side*9.)
		if metres%200<80:
			var cap := edge+Vector3.UP*(.7+.09*sin(metres))
			beam(edge-Vector3.UP*.35,cap,.1,.1,"695447")
			beam(cap,road.drape(end+side*9.)+Vector3.UP*(.7+.09*sin(metres+5)),.12,.24,"988674")
		elif metres%200==105:
			beam(edge,edge+Vector3.UP*1.6,.07,.07,"966341")
			beam(edge+Vector3.UP*1.4-side*.24,edge+Vector3.UP*1.4+side*.24,.08,.53,"466048")
		elif metres%200==130:
			beam(edge+Vector3.UP*.25,edge+Vector3.UP*.25+forward*3.,.69,.58,"867d70")
			beam(edge+Vector3.UP*.61,edge+Vector3.UP*.61+forward*3.,.32,.35,"a69b87")
		elif metres%375==90:
			var wreck: Vector3 = road.drape(p-side*10.)
			var axis := forward.rotated(Vector3.UP,.18)
			beam(wreck+Vector3.UP*.38,wreck+Vector3.UP*.39+axis*4.6,1.96,.72,"703823")
			beam(wreck+Vector3.UP*.86+axis,wreck+Vector3.UP*1.1+axis*3.35,1.62,.48,"322a27")
			for offset in [.8,3.7]:
				var axle: Vector3 = wreck+axis*offset+Vector3.UP*.28
				beam(axle-side*1.04,axle+side*1.04,.64,.56,"242324")
		if metres%50==0:
			var base: Vector3 = road.drape(p-side*16.)-Vector3.UP*.55
			var top := base+Vector3.UP*9.5+side*.56*sin(metres)
			beam(base,top,.22,.22,"654331")
			beam(top-side*1.4,top+side*1.4,.17,.18,"695144")
			if wire.is_finite():
				var last := wire
				for j in range(1,9):
					var t := j/8.
					var next := wire.lerp(top,t)-Vector3.UP*(6.*t*(1.-t))
					beam(last,next,.035,.035,"302924")
					last = next
			wire = top
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .81
	batch.publish(parent,"Roadside",mat)
