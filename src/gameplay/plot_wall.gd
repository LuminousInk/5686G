class_name PlotWall
extends RefCounted

# The perimeter. Nobody built it: strings of cars left on the old sidings, loose container stacks where there is no track,
# and one car missing at each entrance. Upgrades turn it into a wall: boards and stairs, battlements and lamps, a gun post.
# Every unit has its own spot on the ring. X follows the wall, +Z faces the yard, and unit 0 stands at the entrance.
const NEAR := 26.0
const BOXES := ["oxide","teal","ochre","oxide","bone","teal"]
const CARS := ["railcar/railcar_orange","railcar/railcar_blue","railcar/railcar_orange"]
const LEGACY_CARS := ["boxcar_oxide","boxcar_teal","boxcar_oxide","boxcar_ochre"]
# Which car the stairs stand against, and which way they climb along it.
const STAIR := [1,1]


# Length of one unit and the height of its roof.
static func span(plot: Dictionary) -> float:
	return (14.4 if plot.get("yard_layout")=="claude_long" else 7.2) if plot.side=="cars" else 6.1


static func top(plot: Dictionary) -> float:
	return 3.7 if plot.side=="cars" else 2.64


static func frames(plot: Dictionary) -> Array:
	return plot.units.map(func(unit): return Transform3D(Basis(Vector3.UP,deg_to_rad(unit[2])),Vector3(unit[0],0,unit[1])))


# Which way along unit 0 the gate lies.
static func gate(plot: Dictionary) -> float:
	var all := frames(plot)
	return -signf((all[0].affine_inverse()*all[1].origin).x)


# Standing spots on top, nearest the gate first.
static func posts(plot: Dictionary) -> Array:
	var all := frames(plot)
	var first:float=gate(plot)*(span(plot)*.5-3.9) if plot.get("yard_layout")=="claude_long" else -gate(plot)*.6
	return [all[0]*Vector3(first,top(plot),-.35),all[mini(2,all.size()-1)]*Vector3(0,top(plot),-.35)]


static func hull(root: Node3D, plot: Dictionary, n: int, high := 0.0) -> Node3D:
	var pick := absi(roundi(plot.units[n][0]*3+plot.units[n][1]))+n
	var id: String = "container_"+BOXES[pick%BOXES.size()]
	if plot.side=="cars":
		id = CARS[(n+roundi(absf(plot.units[0][1])))%CARS.size()] if plot.get("yard_layout")=="claude_long" else LEGACY_CARS[pick%LEGACY_CARS.size()]
	if plot.side=="boxes":
		var original := preload("res://private_preview/authentic_container_visual.gd").mount_plot(root,BOXES[pick%BOXES.size()],Vector3(span(plot)-.4,top(plot)-.06,2.4),high,180.0*(pick%2))
		if original:return original
	var model := Visuals.mount(root,{"mesh_path":YardSet.FREIGHT % id})
	if not model:
		model = PlotBuild.part(root,[1,"box",0,0,0,span(plot)-.4,top(plot)-.06,2.4,0,["red","green","steel"][pick%3]],{"main":"#6f6a5f","trim":"#b0742c"})
	if plot.get("yard_layout")=="claude_long":YardShade.simplify(model,id)
	model.position.y += high
	model.rotation_degrees.y += 180.0*(pick%2)
	return model


# As found. The train simply stands there; the containers were set down in a hurry.
static func found(body: StaticBody3D, plot: Dictionary) -> void:
	var all := frames(plot)
	var dice := RandomNumberGenerator.new()
	dice.seed = 31+roundi(plot.units[0][0]*7+plot.units[0][1])
	var pair_rows:Array=[]
	for n in all.size():
		var spots := [Transform3D.IDENTITY]
		if plot.side=="boxes":
			spots = [loose(dice,12,Vector3(0,0,-.5),.5)]
			if n%3!=1:
				spots.append(spots[0]*loose(dice,7,Vector3(0,2.59,0),.25))
			if n%3==0 and n>0:
				spots.append(loose(dice,14,Vector3(-.6,0,-4.6),.7)*Transform3D(Basis(Vector3.UP,PI/2),Vector3.ZERO))
			elif n%3==1:
				spots.append(loose(dice,20,Vector3(.8,0,-3.7),.4))
		for k in spots.size():
			var root := Node3D.new()
			root.transform = body.transform.affine_inverse()*all[n]*spots[k]
			body.add_child(root)
			var model := hull(root,plot,(n+k*2)%all.size() if k else n)
			solid(body,root,Vector3(0,top(plot)*.5,0),Vector3(span(plot),top(plot)-.06,2.4))
			preload("res://private_preview/source_gate_flank.gd").mount(body,root,model,plot,n,k)
			if plot.side=="cars" and k==0:
				pair_rows.append([root,model])
	if plot.side=="cars":
		preload("res://private_preview/source_gate_flank.gd").mount_pairs(body,plot,pair_rows)


static func loose(dice: RandomNumberGenerator, turn: float, at: Vector3, slip: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,deg_to_rad(dice.randf_range(-turn,turn))),at+Vector3(dice.randf_range(-slip,slip),0,dice.randf_range(-slip,slip)))


static func raise(body: StaticBody3D, plot: Dictionary, tier: int) -> Array:
	var parts := []
	var all := frames(plot)
	for n in all.size():
		var root := Node3D.new()
		root.transform = body.transform.affine_inverse()*all[n]
		body.add_child(root)
		var tall: bool = plot.side=="boxes" and n%3==2
		line(body,root,parts,plot,n,tall)
		var way: Array = plot.get("stair",STAIR)
		if n==int(way[0]):
			stairs(body,root,parts,top(plot),way[1])
		if tier>1:
			battlement(body,root,parts,plot,n,tall)
		if tier>2 and n==0:
			gunpost(root,parts,Vector3(gate(plot)*(span(plot)*.5-2.1) if plot.get("yard_layout")=="claude_long" else gate(plot)*1.5,top(plot),0))
	return parts


static func add(parts: Array, root: Node3D, row: Array) -> void:
	var node := PlotBuild.part(root,row,{"main":"#6f6a5f","trim":"#b0742c"})
	node.set_meta("tier",row[0])
	parts.append(node)


# A finished piece from the hand-building set, with its simple twin beyond NEAR.
static func kit(parts: Array, root: Node3D, tier: int, id: String, at: Vector3, size: Vector3, turn: float) -> void:
	for far in ["","_far"]:
		var model := Visuals.mount(root,{"mesh_path":"res://archive/build/%s%s.gltf" % [id,far]})
		if not model:
			continue
		model.position = at
		model.scale = size
		model.rotation_degrees.y = turn
		model.set_meta("tier",tier)
		parts.append(model)
		if not ResourceLoader.exists("res://archive/build/%s_far.gltf" % id,"PackedScene"):
			return
		for mesh in model.find_children("*","GeometryInstance3D",true,false):
			if far:
				mesh.visibility_range_begin = NEAR
			else:
				mesh.visibility_range_end = NEAR


# Colliders sit directly on the plot so the raiders' walking map can read them.
static func solid(body: StaticBody3D, root: Node3D, at: Vector3, size: Vector3) -> void:
	var hit := CollisionShape3D.new()
	hit.shape = BoxShape3D.new()
	hit.shape.size = size
	hit.transform = root.transform*Transform3D(Basis(),at)
	body.add_child(hit)


static func keep(parts: Array, model: Node3D) -> void:
	model.set_meta("tier",1)
	parts.append(model)


static func line(body: StaticBody3D, root: Node3D, parts: Array, plot: Dictionary, n: int, tall: bool) -> void:
	var wide := span(plot)
	var high := top(plot)
	solid(body,root,Vector3(0,high*.5,0),Vector3(wide,high,2.4))
	keep(parts,hull(root,plot,n))
	# Neighbours meet at an angle, so their boards overlap at slightly different heights.
	var boards := maxi(roundi(wide/2.4),3)
	for b in boards:
		kit(parts,root,1,"floor",Vector3((b-(boards-1)*.5)*wide/boards,high-.1+.012*(n%2),0),Vector3(wide/boards*.5+.02,.56,1.16),180.0*((b+n)%2))
	if tall:
		for level in 2:
			var back := hull(root,plot,(n+level+1)%plot.units.size(),level*2.59)
			back.position.z = -2.46-level*.1
			back.rotation_degrees.y += 2.0*level-1.0
			keep(parts,back)
		solid(body,root,Vector3(0,2.58,-2.46),Vector3(6.06,5.16,2.4))
	elif n%2==0 and n>0 and plot.side=="boxes":
		var car := Visuals.mount(root,{"mesh_path":"res://archive/temple/covered_car.gltf"})
		if car:
			car.position = Vector3(.5-n*.2,0,-2.4)
			car.rotation = Vector3(0,PI/2+(n%5-2)*.07,.05*(n%3-1))
			keep(parts,car)
			solid(body,root,Vector3(car.position.x,.7,-2.4),Vector3(4.4,1.4,1.85))


static func stairs(body: StaticBody3D, root: Node3D, parts: Array, high: float, way: float) -> void:
	# Drawn for a container roof and stretched for a boxcar, which keeps the slope.
	var grow := high/2.64
	kit(parts,root,1,"stairs",Vector3(-.3*grow*way,0,1.78),Vector3(.57,high/2.6,1.15*grow),-90*way)
	kit(parts,root,1,"floor",Vector3(2.3*grow*way,high-.1,1.78),Vector3(.32*grow,.56,.57),0)
	for z in [1.28,2.3]:
		kit(parts,root,1,"post",Vector3(2.5*grow*way,0,z),Vector3(1,(high-.08)/2.6,1),0)
	var ramp := CollisionShape3D.new()
	ramp.shape = ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for z in [1.2,2.36]:
		points.append_array([Vector3(-2.6*grow*way,0,z),Vector3(2.6*grow*way,0,z),Vector3(2.0*grow*way,high,z),Vector3(2.6*grow*way,high,z)])
	ramp.shape.points = points
	ramp.transform = root.transform
	body.add_child(ramp)


static func battlement(body: StaticBody3D, root: Node3D, parts: Array, plot: Dictionary, n: int, tall: bool) -> void:
	var high := top(plot)
	var count := roundi(span(plot)/3.4) if plot.get("yard_layout")=="claude_long" else 2
	var step := span(plot)/count
	# A stack behind the walk is shield enough.
	if tall:
		return
	solid(body,root,Vector3(0,high+.28,-1.1),Vector3(span(plot),.56,.1))
	for k in count:
		var x := (k-(count-1)*.5)*step
		var pick := n*count+k
		kit(parts,root,2,"half_wall",Vector3(x,high,-1.08),Vector3(step*.5,.51,1),180.0*(pick%2))
		kit(parts,root,2,"corrugated_wall",Vector3(x,high+.1,-1.16),Vector3(step*.54,.5+.03*(pick%3),.5),180.0*(pick%2)+(pick%3-1)*1.5)
		solid(body,root,Vector3(x,high+.9,-1.14),Vector3(step*.52,.8,.1))
	if n%2==1 or (plot.side=="cars" and plot.get("yard_layout")=="claude_long"):
		kit(parts,root,2,"light",Vector3(0,high,-.85),Vector3.ONE,0)


static func gunpost(root: Node3D, parts: Array, at: Vector3) -> void:
	for a in [-1.05,1.05]:
		for z in [-.98,.98]:
			add(parts,root,[3,"box",at.x+a,at.y,z,.11,2.3,.11,0,"steel"])
	kit(parts,root,3,"roof",at+Vector3.UP*2.28,Vector3(1.3,1,1.25),0)
