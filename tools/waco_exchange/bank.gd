extends "plaza.gd"

func longitudinal(x,z0,z1):
	var car=game.car
	player.position=car.position+Vector3(1.6,-.52,0)
	if not car.enter_vehicle():return false
	var heading=signf(z1-z0)
	car.position=point(x,z0,.74)
	car.rotation=Vector3(0,PI if heading<0 else 0.0,0)
	car.linear_velocity=Vector3.ZERO
	car.angular_velocity=Vector3.ZERO
	var hp=car.hp
	hits.clear()
	var drift=0.
	var air=0
	var peak=0.
	var pace=100.
	for tick in 2050:
		await physics_frame
		var pos=car.position-center
		if (pos.z-z1)*heading>=0:break
		drift=maxf(drift,absf(pos.x-x))
		peak=maxf(peak,absf(car.linear_velocity.y))
		var tires=0
		for wheel in car.wheels:
			if wheel.grounded:tires+=1
		if tick>60 and tires==0:air+=1
		if pos.z< -100 and pos.z> -123:pace=minf(car.pace(),pace)
		var vec=car.global_basis.inverse()*Vector3(x-pos.x,0,heading*6)
		var steer=clampf(atan2(vec.x,vec.z)*2.5,-1.,1.)
		var speed=8.5 if absf(z1-pos.z)>12 else 5.
		car.drive(Vector2(steer,clampf((speed-car.pace())*.2,-.5,.8)))
	car.drive(Vector2.ZERO,true)
	for tick in 240:
		await physics_frame
		if car.linear_velocity.length()<.5:break
	var stop=car.position-center
	var exited=car.exit_vehicle()
	var passed=(stop.z-z1)*heading>=0 and drift<1.25 and air==0 and hp==car.hp and hits.is_empty() and exited
	print("CLIMB ",z0," -> ",z1," x=",x," end=",stop," pace_min_at_bank=",pace," drift=",drift," airborne_frames=",air," peak_vertical=",peak," hp_loss=",hp-car.hp," hits=",hits," exit=",exited," pass=",passed)
	for tick in 30:await physics_frame
	return passed

func run():
	if not await load_site():
		quit(1)
		return
	for column in 19:
		var x:=111.5+4.*column
		var bad=0
		var steep=0.
		for dz in range(-140,-69):
			var at=point(x,dz,.6)
			var fit=game.car.space.footing(at,PI)
			if fit==null or not game.car.space.open(fit):bad+=1
			var hit=game.ray(at+Vector3.UP*3.,at-Vector3.UP*3.,excluded)
			if hit.is_empty():
				bad+=1
			else:
				steep=maxf(steep,rad_to_deg(acos(clampf(hit.normal.y,-1.,1.))))
		if bad>0:
			ok=false
		print("PARK bank x=",x," failures=",bad," peak=",steep)
	game.car.body_entered.connect(contact)
	for route in [[115.5,-55.,-145.],[115.5,-145.,-55.],[143.5,-68.,-138.]]:
		if not await longitudinal(route[0],route[1],route[2]):ok=false
	if not await cross(34,-91,171):ok=false
	print("BANK travel ",ok)
	quit(0 if ok else 1)
