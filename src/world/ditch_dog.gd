extends Node3D

# A local scavenger patrol beside the wash, outside the turntable and defence lanes.
# Its animation player drives the joints. The parent moves the whole character.
const Stock = preload("res://world/model_stock.gd")
const LOOP := 15.65
const START := Vector3(-12.37,.015,-14.15)
const RADIUS := Vector2(1.65,2.22)
var creature: Node3D
var clock := 0.
var walking := false
var look: Node3D
var player: AnimationPlayer


func setup(yard: Node3D,visitor: Node3D) -> void:
	name = "DitchDog"
	look = visitor
	yard.add_child(self)
	position = START
	creature = Stock.place(self,80,Vector3.ZERO,0.,.77,99.)
	if not creature:
		queue_free()
		return
	player = Stock.cycle(creature,"Idle")
	if player:
		# It may be inspected before the first physics tick on a paused map.
		player.advance(0.)


func moving(now: bool) -> void:
	if walking==now:
		return
	walking = now
	var take := "Sneaky Walk Cycle" if walking else "Idle"
	player = Stock.cycle(creature,take,1.03 if walking else .91,.28)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(creature) or not is_instance_valid(look):
		return
	var to_visitor := look.global_position-global_position
	to_visitor.y = 0.
	var distance := to_visitor.length_squared()
	if player:
		player.active = distance<105.*105.
	if distance>105.*105.:
		return
	var aim := to_visitor
	if distance<3.85*3.85:
		moving(false)
	else:
		clock = fmod(clock+delta,LOOP)
		var t := clampf((clock-2.85)/10.72,0.,1.)
		var theta := t*TAU
		position = START+Vector3(sin(theta)*RADIUS.x,0.,(1.-cos(theta))*RADIUS.y)
		moving(t>0. and t<1.)
		aim = Vector3(cos(theta)*RADIUS.x,0.,sin(theta)*RADIUS.y)
	if aim.length_squared()>.0025:
		rotation.y = lerp_angle(rotation.y,atan2(aim.x,aim.z),1.-exp(-delta*4.35))
