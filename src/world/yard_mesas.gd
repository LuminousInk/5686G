class_name YardMesas
extends RefCounted

# The edge of the Hill Country: low limestone hills that wear down in steps, hard ledge over soft marl, under a flat
# caprock. Cedar and oak hold the benches. The ledges lie at the same heights in every hill. Spoil heaps of
# caliche sit behind the shed.
# Raids come over the rise at 101 metres straight out of each gate, so those three lanes stay open.
# X, Z, half length, half width, heading, height.
const MESAS := [
	[-44,-116,31,17,8,13],[6,-126,30,16,-6,10],[54,-112,27,18,12,15],
	[-124,-54,29,26,20,14],[-150,4,22,30,-8,12],[-130,60,31,23,14,13],[-114,122,28,22,-30,10],
	[118,-52,22,22,4,12],[278,-30,20,50,8,17],[84,122,27,16,-10,10],[132,-172,38,23,24,16]]
# Low clay mounds: X, Z, radius, height.
const MOUNDS := [[-34,-52,8,4.2],[-22,-56,6,2.8],[-12,-53,7.5,4.6],[9,-54,7.5,3.8],[20,-57,8,4.8],[33,-52,7,3.2],[-78,30,7,2.8],[78,-14,7,3.0],[82,58,8,3.2]]
# Seen from anywhere on the walls, reached by nobody in a hurry.
const FAR := [[-560,-430,230,100,24,34],[-250,-690,280,90,-8,40],[330,-640,210,110,14,32],[640,-250,160,130,-30,36],[-690,60,150,170,6,31],[-520,420,190,110,-20,30],[560,330,200,120,16,28]]
const BED := 2.3
const TALUS := [[-.10,1.62],[.0,1.50],[.05,1.40],[.10,1.31]]
const CLAY := [[-.15,1.14],[.0,1.0],[.13,.93],[.29,.84],[.46,.73],[.62,.60],[.76,.46],[.87,.32],[.95,.18],[.99,.08],[1.0,.0]]
static var kept := {}


static func ready() -> bool:
	return ResourceLoader.exists("res://archive/canyon/cliff_color.webp","Texture2D")


# Spots on the benches and tops where something could take root: [place, how level].
static func perches(id: int, count: int, dice: RandomNumberGenerator) -> Array:
	var found := []
	var faces: PackedVector3Array = kept[id].get_faces()
	for i in count:
		var n := dice.randi()%(faces.size()/3)*3
		var u := sqrt(dice.randf())
		var v := dice.randf()
		var at := faces[n]*(1-u)+faces[n+1]*u*(1-v)+faces[n+2]*u*v
		var level := absf((faces[n+1]-faces[n]).cross(faces[n+2]-faces[n]).normalized().y)
		if level>.66:
			found.append(at)
	return found


# Whether a spot is under rock, or within `spare` metres of its foot.
static func covers(at: Vector2, spare := 0.0) -> bool:
	for row in MESAS:
		var here := (at-Vector2(row[0],row[1])).rotated(deg_to_rad(row[4]))
		if Vector2(here.x/(row[2]*1.5+spare),here.y/(row[3]*1.5+spare)).length()<1:
			return true
	return MOUNDS.any(func(row): return at.distance_to(Vector2(row[0],row[1]))<row[2]+spare)


static func skin() -> ShaderMaterial:
	var stone := ShaderMaterial.new()
	stone.shader = preload("res://world/yard_mesa.gdshader")
	stone.set_shader_parameter("cliff",load("res://archive/canyon/cliff_color.webp"))
	stone.set_shader_parameter("cliff_normal",load("res://archive/canyon/cliff_normal.webp"))
	stone.set_shader_parameter("soil",load("res://world/materials/ground037_alb_ht.webp"))
	return stone


static func build(root: Node3D, ground: Callable) -> void:
	var stone := skin()
	var chalk: ShaderMaterial = stone.duplicate()
	chalk.set_shader_parameter("chalk",1.0)
	var body := StaticBody3D.new()
	body.name = "Mesas"
	root.add_child(body)
	for i in MESAS.size():
		raise(body,MESAS[i],i,stone,ground,132,true)
	for i in MOUNDS.size():
		var row: Array = MOUNDS[i]
		raise(body,[row[0],row[1],row[2],row[2]*.86,i*37,row[3]],40+i,chalk,ground,48,true)
	for i in FAR.size():
		raise(body,FAR[i],80+i,stone,ground,110,false)


static func raise(body: StaticBody3D, row: Array, id: int, stone: Material, ground: Callable, sectors: int, solid: bool) -> void:
	if not kept.has(id):
		kept[id] = shape(row,id,ground,sectors)
	var mesh: ArrayMesh = kept[id]
	var view := MeshInstance3D.new()
	view.name = "Mesa%d" % id
	view.mesh = mesh
	view.material_override = stone
	view.layers |= Visuals.BOUNCED
	view.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if not solid:
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(view)
	if solid:
		var hit := CollisionShape3D.new()
		var walls := ConcavePolygonShape3D.new()
		walls.set_faces(mesh.get_faces())
		hit.shape = walls
		body.add_child(hit)


# Rows of [height share, radius share, metres in or out] from the foot of the talus to the top.
static func profile(high: float, clay: bool) -> Array:
	if clay:
		return CLAY.map(func(step): return [step[0],step[1],0.0,0.0])
	var rows := TALUS.map(func(step): return [step[0],step[1],0.0,0.0])
	# Riser, then a bench of grass sloping back to the next one.
	var steps := maxi(roundi(high*.72/BED),2)
	for n in steps:
		var low := lerpf(.13,.86,float(n)/steps)
		var up := .73/steps
		var out := lerpf(1.27,.84,float(n)/steps)
		var back := .43/steps
		var tall := .34+.18*float(n%2)
		rows.append([low,out,.0,.5])
		rows.append([low+up*tall*.5,out-.004,.12,.8])
		rows.append([low+up*tall,out-.006,.22,.8])
		rows.append([low+up*(tall+.08),out-.03,.0,.5])
		rows.append([low+up*.78,out-back*.6,.0,.2])
	for step in [[.86,.835,-.1,.6],[.92,.83,.30,.9],[.985,.822,.34,.9],[1.0,.79,.0,.5],[1.02,.62,.0,.2],[1.035,.32,.0,.1],[1.04,.0,.0,.0]]:
		rows.append(step)
	return rows


static func shape(row: Array, id: int, ground: Callable, sectors: int) -> ArrayMesh:
	var clay := id>=40 and id<80
	var high: float = row[5]
	var centre := Vector2(row[0],row[1])
	var turn := -deg_to_rad(row[4])
	var base: float = ground.call(centre.x,centre.y)
	# Far mesas are ten times the size, so their joints are too.
	var grain := 1.0 if id<80 else .22
	var rough := FastNoiseLite.new()
	rough.seed = 5686
	rough.frequency = 1.0
	rough.fractal_type = FastNoiseLite.FRACTAL_NONE
	var rows := profile(high,clay) if id<80 else profile(high,false)
	var foot := []
	for s in sectors:
		var a := TAU*s/sectors
		var way := Vector2(cos(a),sin(a))
		var round := pow(pow(absf(way.x),2.7)+pow(absf(way.y),2.7),-1/2.7)
		var local := Vector2(way.x*row[2],way.y*row[3])*round
		var rim := centre+local.rotated(turn)
		var p := rim*grain
		# Broad bays and buttresses, then the joints the wall breaks along.
		var bays := rough.get_noise_2d(p.x*.031,p.y*.031+id)*.30+rough.get_noise_2d(p.x*.083+40,p.y*.083)*.13
		var joint := 1-smoothstep(.0,.20,absf(rough.get_noise_2d(p.x*.105+9,p.y*.105+id*3)))
		var flute := 1-smoothstep(.0,.30,absf(rough.get_noise_2d(p.x*.31,p.y*.31+70)))
		foot.append([rim-centre,bays,joint,flute,rim.distance_to(centre)])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rows.size():
		var step: Array = rows[r]
		for s in sectors:
			var edge: Array = foot[s]
			var share: float = step[1]*(1+edge[1]*minf(1.0,step[1]*1.4))
			var metres: float = step[2]-step[3]*(edge[2]*1.9+edge[3]*.55)
			if step[3]==0 and step[1]>0:
				# Rills down the loose slopes.
				metres -= (edge[3]*.9+edge[2]*1.5)*(1.0-absf(step[0]-.35))*(.62 if clay else 1.0)
			var at: Vector2 = centre+edge[0]*maxf(share+metres/grain/edge[4],0.0)
			var y: float = high*step[0]
			var wear := rough.get_noise_3d(at.x*grain*.34,y*grain*.7,at.y*grain*.34)
			if step[1]>0:
				at += edge[0].normalized()*wear*(.55 if step[3]>0 else .8)/grain
			y += rough.get_noise_2d(at.x*grain*.09,at.y*grain*.09+id)*(.045*high if step[0]>.9 or clay else .012*high)
			if step[0]<=.12:
				y += lerpf(ground.call(at.x,at.y),base,smoothstep(0,.12,step[0]))-(.8 if step[0]<0 else 0.0)
			else:
				y += base
			tool.add_vertex(Vector3(at.x,y,at.y))
	for r in rows.size()-1:
		for s in sectors:
			var a := r*sectors+s
			var b := r*sectors+(s+1)%sectors
			for i in [a,b,a+sectors,b,b+sectors,a+sectors]:
				tool.add_index(i)
	tool.generate_normals()
	return tool.commit()


# The land from the graded yard out to the horizon, for as long as nobody has driven out and woken the real county.
static func floor(ground: Callable, soil: Material) -> MeshInstance3D:
	const SPOKES := 144
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [70.0,88.0,104.0,117.0,124.0,128.0]
	while rings[-1]<1900:
		rings.append(rings[-1]*1.075+2)
	for r in rings.size():
		for s in SPOKES:
			var a := TAU*s/SPOKES
			# Square, like the yard it surrounds, easing to round further out.
			var way := Vector2(cos(a),sin(a))
			way *= lerpf(1/maxf(absf(way.x),absf(way.y)),1.0,smoothstep(130,420,float(rings[r])))
			var at: Vector2 = way*float(rings[r])
			var y: float = ground.call(at.x,at.y)*(1-smoothstep(500,1300,rings[r]))-(1.6 if r==0 else .45 if r<4 else .0)
			tool.add_vertex(Vector3(at.x,y,at.y))
	for r in rings.size()-1:
		for s in SPOKES:
			var a := r*SPOKES+s
			var b := r*SPOKES+(s+1)%SPOKES
			for i in [a,b,a+SPOKES,b,b+SPOKES,a+SPOKES]:
				tool.add_index(i)
	tool.generate_normals()
	var view := MeshInstance3D.new()
	view.name = "Valley"
	view.mesh = tool.commit()
	view.material_override = soil
	view.layers |= Visuals.BOUNCED
	view.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return view
