class_name YardDrift
extends RefCounted

# Sand banked against whatever the west wind meets first: containers, sheds and the outer walls. One mesh, one draw.
const WIND := Vector2(.86,-.5)


static func against(boxes: Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dice := RandomNumberGenerator.new()
	dice.seed = 404
	var rough := FastNoiseLite.new()
	rough.seed = 12
	rough.frequency = .32
	for box in boxes:
		skirt(tool,box[0],box[1],box[2],rough,dice)
	tool.generate_normals()
	return tool.commit()


# Walk the footprint, laying a low bank whose height follows the wind and the noise.
static func skirt(tool: SurfaceTool, at: Vector2, half: Vector2, turn: float, rough: FastNoiseLite, dice: RandomNumberGenerator) -> void:
	var rim: Array[Vector2] = []
	var outs: Array[Vector2] = []
	var corners := [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]
	for i in 4:
		var a: Vector2 = corners[i]*half
		var b: Vector2 = corners[(i+1)%4]*half
		var out: Vector2 = Vector2(b-a).normalized().orthogonal()
		if out.dot(a)<0:
			out = -out
		var steps := maxi(2,int(a.distance_to(b)/.45))
		for s in steps+1:
			rim.append(a.lerp(b,s/float(steps)).rotated(turn))
			outs.append(out.rotated(turn))
	var lean := dice.randf_range(.75,1.15)
	var rings := [[-.06,1.0],[.10,.80],[.34,.42],[.68,.13],[1.0,-.06]]
	for i in rim.size():
		var j := (i+1)%rim.size()
		for r in rings.size()-1:
			var quad: Array[Vector3] = []
			for pick in [[i,r],[j,r],[j,r+1],[i,r+1]]:
				var spot: Vector2 = at+rim[pick[0]]
				var out: Vector2 = outs[pick[0]]
				var facing := .5-.5*out.dot(WIND)
				var n := .5+.5*rough.get_noise_2dv(spot)
				var high := (.05+.30*facing*facing)*lean*(.45+n)
				var wide := (.28+.95*facing)*(.55+.9*n)
				var spread: Vector2 = spot+out*wide*rings[pick[1]][0]
				quad.append(Vector3(spread.x,high*rings[pick[1]][1],spread.y))
			for k in [0,1,2,0,2,3]:
				tool.set_smooth_group(0)
				tool.add_vertex(quad[k])
