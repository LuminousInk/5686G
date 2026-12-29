extends "res://tests/brazos_cutout.gd"

# Run on the live main scene. The northern highway test can also inherit
# this script and call roundhouse_start() in place of its cold entry.
const MERGE_NORTH := 8240.

func run() -> void:
	var zone=load("res://main.tscn").instantiate()
	root.add_child(zone)
	for i in 15:
		await physics_frame
	game=zone.get_node("Game")
	var ok:=await roundhouse_start()
	print("PASS Roundhouse to I-35" if ok else "FAIL Roundhouse to I-35"," at ",game.car.position)
	quit(0 if ok else 1)


# Walk past the target and workbench, then use the actual Drive prompt.
func board_at_depot() -> bool:
	var player=game.player
	var car=game.car
	if OS.has_environment("BRAZOS_TRACE"):
		trace=FileAccess.open(OS.get_environment("BRAZOS_TRACE"),FileAccess.WRITE)
		if not trace:
			return false
		trace.store_line("physics_tick,mode,x,y,z")
	print("Roundhouse at ",player.position," truck ",car.position," facing ",car.global_basis.z," player HP ",game.hp," hull ",car.hp)
	if player.position.distance_to(Vector3(-3,0,11))>.1 or car.position.distance_to(car.HOME)>.1 or car.driving:
		return false
	for mark in [Vector2(2,9.8),Vector2(8,10.1),Vector2(13,14),Vector2(15.4,18.8),Vector2(18.9,19.72)]:
		if not await walk(mark,null,true):
			printerr("Footpath blocked ",player.position," toward ",mark)
			return false
	for tick in 60:
		var aim:Vector3=(car.position+Vector3.UP*.95-player.camera.global_position).normalized()
		var yaw:float=wrapf(player.rotation.y-atan2(-aim.x,-aim.z),-PI,PI)
		var pitch:float=player.camera.rotation.x-asin(aim.y)
		player.look(Vector2(yaw,pitch).limit_length(.09))
		sample_route("aim",player.position)
		await physics_frame
		if absf(yaw)+absf(pitch)<.002:
			break
	print("Reached buggy ",player.position," focus ",game.focus()," aim ",game.aim(3.5)," tick ",steps)
	return game.aim(3.5)==car and game.focus().begins_with("Drive") and game.interact() and car.driving


# Freight aisle between the boxcars, right at the end of the siding,
# then through town to a 13 m left turn onto the northbound carriageway.
func exit_line() -> PackedVector2Array:
	var path:=PackedVector2Array()
	for x in range(26,59):
		path.append(Vector2(x,23.9))
	for i in range(1,56):
		var t:=i/56.
		path.append(Vector2(58+t*24.,23.9+11.1*smoothstep(0.,1.,t)))
	for x in range(82,215):
		path.append(Vector2(x,35.))
	for i in 36:
		path.append(Vector2(214.5,22.)+Vector2(0,13).rotated(-PI*.5*i/35.))
	for z in range(21,-25,-1):
		path.append(Vector2(227.5,z))
	return path


func roundhouse_start() -> bool:
	if not await board_at_depot():
		return false
	var car=game.car
	var world=game.corridor
	var path:=exit_line()
	var contacts:=[]
	var alert:=func(other):
		contacts.append(other.name)
		printerr("Hull touching ",other.get_path()," at ",car.position," pace ",car.pace())
	car.body_entered.connect(alert)
	var previous:Vector3=car.position
	var nearest:=0
	var distance:=0.
	var peak_lane:=0.
	var peak_gap:=0.
	var road=world.roads[0]
	var phase:=0
	var brake:=0
	var max_air:=0.
	for tick in 8800:
		await physics_frame
		var pos:Vector3=car.position
		var at:=Vector2(pos.x,pos.z)
		var vv:float=car.pace()
		var north:float=world.position.z-pos.z
		var step_m:=pos.distance_to(previous)
		distance+=step_m
		max_air=maxf(max_air,car.airborne)
		previous=pos
		if not contacts.is_empty() or car.get_contact_count()>0 or not car.driving or step_m>.6 or car.hp!=160 or game.hp!=100:
			printerr("Unsafe drive ",tick," ",pos," step ",step_m," HP ",game.hp," hull ",car.hp)
			return false
		if world.sectors.failed or world.chunks.size()>5 or (world.active and not world.chunks.has(world.cell)):
			printerr("Stream failed ",tick," ",pos)
			return false
		var heading:Vector3
		var target:=18.
		var gain:=lerpf(2.5,4.5,clampf(vv/18,0,1))
		var offset:=0.
		# The truck starts nose west. Pull left, brake, back right until
		# the projected rear axle clears the boxcars, brake, then pull left.
		if phase<5:
			var yaw:float=atan2(car.global_basis.z.x,car.global_basis.z.z)
			var rear:Vector3=pos+car.spec.axles.rear*car.global_basis.z
			var end_z:float=rear.z+5.4*(1-sin(yaw))
			sample_route("turn%d" % phase,pos)
			if tick>1000:
				printerr("Turn stalled ",pos," phase ",phase)
				return false
			match phase:
				0:
					car.drive(Vector2(1.,clampf((2.4-vv)*.43,.1,.53)))
					if yaw>-.55 or pos.z>21.8:
						phase=1
						brake=0
				1,3:
					var sign_drive:=1. if phase==1 else -1.
					car.drive(Vector2(-sign_drive,-.62*sign_drive if vv*sign_drive>.9 else 0.),true)
					if absf(vv)<.08:brake+=1
					if brake>=30:
						print("Turn stop ",pos," yaw ",rad_to_deg(yaw)," pace ",vv)
						phase+=1
				2:
					car.drive(Vector2(-1.,clampf((-1.85-vv)*.55,-.49,-.11)))
					if end_z<24.65:
						phase=3
						brake=0
				4:
					car.drive(Vector2(1.,clampf((3.2-vv)*.39,.09,.49)))
					if yaw>1.28:
						print("Cleared siding ",pos," yaw ",rad_to_deg(yaw))
						phase=5
			continue
		if north<7360:
			sample_route("yard" if pos.x<70 else "temple",pos)
			while nearest+1<path.size() and at.distance_squared_to(path[nearest+1])<=at.distance_squared_to(path[nearest]):
				nearest+=1
			var look:=nearest
			while look+1<path.size() and at.distance_to(path[look])<clampf(vv*.85,4.7,11.):
				look+=1
			offset=at.distance_to(path[nearest])
			peak_gap=maxf(peak_gap,offset)
			var goal:=Vector3(path[look].x,pos.y,path[look].y)
			heading=car.global_basis.inverse()*(goal-pos)
			target=6. if pos.x<83 else 14. if pos.x<181 else 6.5
			if pos.z<21:target=10.
			if offset>3.5:
				printerr("Missed path by ",offset," at ",pos," near ",nearest)
				return false
		else:
			sample_route("i35",pos)
			var centre:Vector3=world.position+road.at_north(north)
			var ahead:Vector3=world.position+road.at_north(north+10.)
			var dir:Vector3=(ahead-centre).normalized()
			var bias:=3.5/maxf(absf(dir.z),.5)
			offset=(pos.x-centre.x-bias)*absf(dir.z)
			peak_lane=maxf(peak_lane,absf(offset))
			if absf(offset)>3.4 or absf(pos.y-centre.y)>2.:
				printerr("Missed lane ",tick," at ",pos," error ",offset," y ",pos.y-centre.y)
				return false
			var look:=clampf(vv*.78,7.,16.)
			var goal:Vector3=world.position+road.at_north(north+look*absf(dir.z))+Vector3.RIGHT*bias
			heading=car.global_basis.inverse()*(goal-pos)
		if tick%300==0:
			print("Drive ",tick," ",pos," north ",north," pace ",vv," delta ",offset," mark ",nearest," hull ",car.hp)
		if north>=MERGE_NORTH:
			car.body_entered.disconnect(alert)
			print("Start connected ",tick," ticks ",distance," m peak town delta ",peak_gap," peak lane drift ",peak_lane)
			print("North ",north," at ",pos," m/s ",vv," heading ",car.global_basis.z," HP ",game.hp," hull ",car.hp," cell ",world.cell," maximum airborne s ",max_air)
			if trace:
				trace.store_csv_line([str(Engine.get_physics_frames()),"handoff",str(pos.x),str(pos.y),str(pos.z)])
				trace.flush()
			if world.sectors.loaded.has("waco_bridge") or max_air>.5 or car.airborne>0:
				return false
			return world.active and world.cell==16 and vv>9. and absf(offset)<1.5 and car.global_basis.z.z<-.9
		var steer:=clampf(atan2(heading.x,heading.z)*gain,-1,1)
		car.drive(Vector2(steer,clampf((target-vv)*.22,-.6,.82)))
	printerr("Timed out ",car.position)
	return false
