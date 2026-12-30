extends StaticBody3D

const Labels := preload("plaques.gd")
const LAMP := Color("ff8b2d")
const READY := Color("76e9b6")
const NODE := preload("res://afterstorm/workshop/breaker.gltf")
const WEST := Vector3(-8.27,.003,.13)
const EAST := Vector3(8.27,.003,.13)
var grid
var index := 0
var blade: Node3D
var connected := false
var light: OmniLight3D
var glass: StandardMaterial3D
var swing := Vector2.ZERO
var tap: Vector3


func setup(yard, which: int) -> void:
	grid = yard
	index = which
	set_meta("afterstorm_circuit",which)
	set_meta("asset_tag","prop.metal_switch")
	name = "WestCutout" if which==0 else "EastCutout"
	position = WEST if which==0 else EAST
	rotation.y = .49 if which==0 else -.49
	var frame: Node3D = NODE.instantiate()
	add_child(frame)
	for mesh in frame.find_children("*","MeshInstance3D",true,false):
		mesh.layers |= Visuals.BOUNCED
		mesh.visibility_range_end = 96.
	Labels.plate(frame,index,Vector3(0,1.524,.198),.309,.14)
	Labels.plate(frame,2,Vector3(0,.821,.206),.285,.067)
	blade = frame.find_child("Blade",true,false)
	light = Labels.lamp(self,Vector3(0,1.79,.282),3.55,LAMP)
	glass = Labels.lens(frame,"Beacon",LAMP)
	tap = frame.find_child("Line",true,false).global_position
	# One body follows the case, a narrow one the actual riser. The wire
	# clearance is enough for the truck and the walkable track stays open.
	for piece in [[Vector3(.57,1.89,.49),Vector3(0,.945,.013)],[Vector3(.144,2.,.144),Vector3(0,2.89,-.136)]]:
		var shape := BoxShape3D.new()
		var part := CollisionShape3D.new()
		shape.size = piece[0]
		part.shape = shape
		part.position = piece[1]
		add_child(part)


func title() -> String:
	return "west" if index==0 else "east"


func label() -> String:
	if not grid.engaged:
		return "Optional line test   [L]" if not grid.repaired else "Test the line   [L]"
	if connected:
		return "Check "+title()+" line"
	return "Throw "+title()+" breaker"


func throw_lever() -> bool:
	if not grid.engaged:
		return grid.request()
	if connected:
		grid.hint()
		return true
	return grid.set_line(index)


func reset(value: bool) -> void:
	connected = value
	swing = Vector2(1. if connected else 0.,0.)
	blade.rotation.x = swing.x*2.43


func tick(delta: float, clock: float, outage: bool, live: float) -> void:
	var target := 1. if connected else 0.
	if absf(swing.x-target)>.0002 or absf(swing.y)>.0003:
		swing = Feel.spring(swing-Vector2(target,0),496.,27.,delta)+Vector2(target,0)
		blade.rotation.x = clampf(swing.x,-.02,1.045)*2.43
	var blink := smoothstep(-.54,.93,sin(clock*4.5-index*.56))
	var level := .025
	var tint := LAMP
	if outage:
		if connected:
			tint = READY
			level = 1.22
		else:
			level = .32+blink*1.58
	elif live>.025:
		tint = READY
		level = live*.78
	glass.emission = tint
	glass.emission_energy_multiplier = level*2.65
	light.light_color = tint
	light.light_energy = level*.63
	light.visible = light.light_energy>.029
