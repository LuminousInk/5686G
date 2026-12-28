class_name RoadWreck
extends RefCounted

# A burning hulk with somewhere to be: up, over, down, and still.
const BURNT := 6.0


static func tick(car: RoadCar, delta: float) -> void:
	car.age += delta
	if not car.landed:
		tumble(car,delta)
	car.look.tick(delta)
	if car.age>BURNT:
		car.queue_free()


static func tumble(car: RoadCar, delta: float) -> void:
	car.vel.y -= RoadCar.FALL*delta
	car.position += car.vel*delta
	car.rotate(car.tumble.normalized(),car.tumble.length()*delta)
	var ground: float = car.foot(car.position+Vector3.UP*.5).y+.35
	if car.position.y>=ground or car.vel.y>=0:
		return
	car.position.y = ground
	car.look.clang(car.position,8)
	if car.vel.y>-3.5:
		# Roof or wheels, whichever is nearer.
		car.landed = true
		var flat := car.basis.y.y<0
		var up := Vector3.DOWN if flat else Vector3.UP
		var ahead := car.basis.z.slide(up)
		ahead = ahead.normalized() if ahead.length()>.1 else car.nose()
		car.basis = Basis(up.cross(ahead).normalized(),up,ahead)
		car.position.y += float(car.spec.height)*.8-.35 if flat else -.35
	car.vel = Vector3(car.vel.x*.62,-car.vel.y*.34,car.vel.z*.62)
	car.tumble *= .6
