extends RefCounted

# Hoisting equipment in the old cut. Coordinates are relative to the camp.
const RUST := "8d3826"
const PIPE := "a9997c"
const DARK := "383432"
const PAINT := "427b79"
const GALV := "746d5e"
const BRASS := "c08a41"
var rig
var kit


func build(works) -> void:
	rig = works
	kit = rig.kit
	var head := Vector3(-42.,30.,-18.6)
	var legs := Vector3(-40.,29.,-48.)
	var high := reservoir(legs)
	var crane := derrick(Vector3(-44.,16.,-3.))
	for dx: float in [-.65,.65]:
		rig.cable(high+Vector3(dx,-4.7,1.9),head+Vector3(dx,0,0),2.91,.059)
		rig.cable(head+Vector3(dx,0,0),crane+Vector3(dx,-1.,0),1.71,.057)
	# The feed pipe comes out of the tank and drops down the sheer face.
	var valve := legs+Vector3(2.05,1.27,8.)
	var drop := valve+Vector3.BACK*5.8
	rig.bar(legs+Vector3.UP*1.27,valve,.57,RUST,"drum")
	rig.bar(valve,drop,.53,PIPE,"drum")
	rig.bar(drop,drop-Vector3.UP*8.8,.53,PIPE,"drum")
	for i in 4:
		var p := drop-Vector3.UP*(.61+i*2.32)
		rig.bar(p,p+Vector3.UP*.28,.71,DARK,"drum")
		rig.bar(p,p-Vector3.BACK*3.07,.18,GALV)
	# Keep the water feed and post above the bridge handrails.
	var tap := drop-Vector3.UP*8.8
	rig.bar(tap,tap+Vector3.BACK*1.38,.48,RUST,"drum")
	for i in 7:
		var foot := Vector3(-45.+2.5*i,28.91,-39.3)
		rig.bar(foot,foot+Vector3.UP*1.57,.12,PIPE)
		if i<6:
			rig.bar(foot+Vector3.UP*1.46,foot+Vector3(2.5,1.46,0),.091,BRASS)
		if i in [2,3,5]:
			kit.place("steel",foot+Vector3(1.23,.51,0),Vector3(2.53,1.39,.087),RUST,Basis(Vector3.RIGHT,.19*i-.66))
	streamer(high+Vector3.UP*1.98,1.04)
	streamer(crane+Vector3.UP*1.3,.66)


func reservoir(foot: Vector3) -> Vector3:
	var deck := foot+Vector3.UP*8.2
	var roof := deck+Vector3.UP*5.9
	for i in 4:
		var rot := Basis(Vector3.UP,i*PI*.5)
		var a := foot+rot*Vector3(2.19,0,2.19)
		var b := deck+rot*Vector3(1.73,0,1.73)
		var c := foot+rot*Vector3(-2.19,0,2.19)
		var d := deck+rot*Vector3(-1.73,0,1.73)
		rig.base(a,Vector3(.96,1.04,.96),GALV)
		rig.bar(a,b,.37,DARK)
		for j in 2:
			var t := .5*j
			var p := a.lerp(b,t)
			var q := c.lerp(d,t)
			rig.bar(p,q,.21,RUST)
			rig.bar(p,c.lerp(d,t+.5),.136,RUST)
			rig.bar(q,a.lerp(b,t+.5),.133,PIPE)
		for j in 7:
			var f := j/7.
			kit.place("steel",b.lerp(d,f),Vector3(.64,.18,1.57),GALV,rot)
	rig.bar(foot,deck,.62,PIPE,"drum")
	kit.place("patinated",deck+Vector3.UP*2.84,Vector3(5.2,5.67,5.2),PAINT)
	for y in [-.06,.24,1.5,2.92,3.16,4.12,5.61]:
		var radius := 5.43 if y>0 else 7.68
		kit.place("patinated",deck+Vector3.UP*y,Vector3(radius,.181,radius),RUST if y<2 else PIPE)
	for i in 24:
		var spoke := Vector3.BACK.rotated(Vector3.UP,TAU*i/24.)
		var next := Vector3.BACK.rotated(Vector3.UP,TAU*(i+1)/24.)
		var top := deck+spoke*3.62+Vector3.UP*1.18
		rig.bar(top,top-Vector3.UP*1.27,.073,DARK)
		rig.bar(top,top+(next-spoke)*3.62,.072,BRASS)
		var ridge := roof+Vector3.UP*1.24
		var angle := Basis(Vector3.UP,TAU*i/24.)*Basis(Vector3.RIGHT,.41)
		kit.place("steel",ridge+angle*Vector3.BACK*1.58,Vector3(.82,.123,3.25),RUST if i%5 else GALV,angle)
		rig.bar(ridge,roof+spoke*3.04,.092,DARK)
	for dx: float in [-.33,.33]:
		rig.bar(foot+Vector3(dx,0,3.87),roof+Vector3(dx,0,3.87),.09,RUST)
	for j in 40:
		var pos := foot+Vector3(0,.25+.34*j,3.85)
		rig.bar(pos-Vector3.RIGHT*.35,pos+Vector3.RIGHT*.35,.069,GALV)
	var mast := roof+Vector3.UP*4.85
	rig.bar(roof,mast+Vector3.UP*2.47,.129,DARK)
	kit.place("beacon",mast+Vector3.UP*2.45,Vector3(.27,.24,.27),"d45629")
	return mast


func derrick(foot: Vector3) -> Vector3:
	var head := foot+Vector3.UP*11.
	var tip := head+Vector3(11.,3.1,-.63)
	var tail := head+Vector3(-4.81,-.4,.29)
	for z: float in [-1.,1.]:
		var end := head+Vector3.BACK*z
		for dx: float in [-1.,1.]:
			var leg := foot+Vector3(dx*2.86,0,z*1.38)
			rig.bar(leg,end,.34,DARK)
			rig.base(leg,Vector3(1.1,1.14,1.2),GALV)
			rig.bar(leg.lerp(end,.36),leg.lerp(end,.36)-Vector3.RIGHT*dx*3.66,.22,RUST)
		var last := tail+Vector3.BACK*z
		for i in range(1,15):
			var at := tail.lerp(tip,i/14.)+Vector3.BACK*z
			var p := at+Vector3.UP*(1.29 if i%2 else 0.)
			rig.bar(last,p,.165,RUST)
			rig.bar(at,at-Vector3.BACK*z,.155,BRASS)
			last = p
		rig.bar(tail+Vector3.BACK*z,tip+Vector3.BACK*z,.21,BRASS)
		rig.bar(tail+Vector3.BACK*z+Vector3.UP*1.29,tip+Vector3.BACK*z+Vector3.UP*1.29,.19,PIPE)
	kit.place("steel",tail-Vector3.UP*.63,Vector3(2.47,2.48,2.88),GALV)
	var hook := tip-Vector3.UP*8.64
	for z: float in [-.56,.56]:
		rig.bar(tip+Vector3.BACK*z,hook+Vector3.BACK*.43*z,.068,DARK)
	kit.place("steel",hook,Vector3(.56,1.07,.75),BRASS)
	rig.bar(head,head+Vector3.UP*6.43,.118,RUST)
	rig.cable(head+Vector3.UP*5.97,tip+Vector3.UP*1.33,.53,.059)
	rig.cable(head+Vector3.UP*5.97,tail,.28,.063)
	return head+Vector3.UP*4.65


func streamer(p: Vector3,extent: float) -> void:
	pennant(rig.layout.root,p,extent)


static func pennant(parent: Node3D,p: Vector3,extent: float) -> void:
	var banner := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.orientation = PlaneMesh.FACE_Z
	banner.rotation.y = PI*.5
	quad.subdivide_width = 27
	quad.subdivide_depth = 6
	quad.size = Vector2(4.92,1.67)*extent
	var canvas := ShaderMaterial.new()
	canvas.shader = preload("res://world/windcloth.gdshader")
	canvas.set_shader_parameter("weathering",preload("res://world/materials/wash.png"))
	banner.mesh = quad
	banner.material_override = canvas
	banner.position = p-Vector3.BACK*quad.size.x*.5-Vector3.UP*quad.size.y*.5
	banner.visibility_range_end = 395.
	banner.extra_cull_margin = 1.
	parent.add_child(banner)
