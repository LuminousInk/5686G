extends RefCounted
# This is only the disposable hostile QA scene; no authored terrain, fixed bodies,
# combat actor, actual explicit ally, threshold, clock or enemy decision is changed.
var town
var armed:bool
var physics:bool
var cast:Array
var bodies:Array=[]


func begin(game)->bool:
	town=game.people
	armed=town.armed
	physics=town.is_physics_processing()
	cast=town.cast
	town.armed=false
	town.set_physics_process(false)
	# Story signals can also invoke refresh; suppress new actors in this test.
	town.cast=[]
	for body in town.here.values():
		if body is Person:
			bodies.append([body,body.is_physics_processing(),body.collision_layer])
			body.set_physics_process(false)
			body.collision_layer=0
	for i in 2:
		await game.get_tree().physics_frame
	return isolated()


func isolated()->bool:
	if town.is_physics_processing() or not town.cast.is_empty() or town.here.size()!=bodies.size():
		return false
	for row in bodies:
		if not is_instance_valid(row[0]) or row[0].collision_layer!=0 or row[0].is_physics_processing():
			return false
	return true


func restore()->bool:
	var ok:=isolated()
	for row in bodies:
		if is_instance_valid(row[0]):
			row[0].collision_layer=int(row[2])
			row[0].set_physics_process(bool(row[1]))
	town.cast=cast
	town.armed=armed
	town.set_physics_process(physics)
	return ok
