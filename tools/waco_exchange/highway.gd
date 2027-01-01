extends "start.gd"

# Run the road on steering and throttle alone, logging each streamed half kilometre.
const START=9140.0
const APPROACH=8240.0
const END=11380.0
const DALLAS=13948.0
const Iron = preload("iron_roles.gd")

func run() -> void:
	var desk := preload("../asset-pipeline/metroplex/checks/arrival.gd").new()
	var from_yard := OS.get_environment("NORTH_FROM_YARD")=="1"
	# Keep the original depot-start fixture's exact actor and car transforms.
	# For the separate highway approach, exercise the title and cache gate.
	if from_yard:
		var zone = load("res://main.tscn").instantiate()
		root.add_child(zone)
		for i in 15:
			await physics_frame
		game = zone.get_node("Game")
	else:
		if not await desk.open(self) or not await desk.land("capitol"):
			printerr("Travel desk unavailable")
			await desk.close()
			quit(1)
			return
		game = desk.host.game
	# Only an explicit 0 tests the fallback bodies. The default remains strict.
	var fallback := OS.get_environment("NORTH_MODELS")=="0"
	print("HIGHWAY ", "fallback bodies" if fallback else "required models")
	var player = game.player
	for child in player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	var car=game.car
	var world=game.corridor
	var road=world.roads[0]
	if from_yard:
		if not await roundhouse_start():
			printerr("Could not reach the northbound lane from the Roundhouse")
			quit(1)
			return
	else:
		player.position = car.position+Vector3(1.6,-.52,0)
		if not car.enter_vehicle():
			printerr("Could not mount the buggy")
			await desk.close()
			quit(1)
			return
		# Preserve the short cold-entry fixture. The longer drive can also
		# approach the Waco load radius from outside, following the actual lane.
		var begin:=APPROACH if OS.get_environment("NORTH_APPROACH")=="1" else START
		var start:Vector3=road.at_north(begin)
		var tangent:Vector3=(road.at_north(begin+2.)-start).slide(Vector3.UP).normalized()
		car.position=world.position+start+Vector3(3.5/maxf(absf(tangent.z),.5),.68,0)
		car.rotation=Vector3(0,atan2(tangent.x,tangent.z),0)
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		world.refresh(car.position)
	var last_cell:=-1
	var waco_seen:=-1
	var reached:={}
	var max_drift:=0.
	var traveled:=0.
	var previous: Vector3=car.position
	var expected_hp: int=car.hp
	var exposure:float=world.director.exposure
	var full_route:=OS.get_environment("NORTH_DALLAS")=="1"
	var contacts: Array=[]
	car.body_entered.connect(func(obstacle):
		print("Contact ",obstacle.get_path()," at ",car.position," speed ",car.pace())
		contacts.append(obstacle.name))
	var output:=OS.get_environment("NORTH_DRIVE")
	var out=FileAccess.open(output if output else "user://north_drive.csv",FileAccess.WRITE)
	out.store_line("tick,north,x,y,z,kmh,drift,chunks,hp,sector")
	var sites:={9500:["waco_bridge","exchange_coach"],9659:["fort_hood","relay_generator"],10633:["nukees","cotton_sedan"],11315:["nukees","pump_wreck"]}
	var finish:=END
	if full_route:
		finish=DALLAS
		sites.merge({
			9620:["waco_bridge","strip_loader"],
			9660:["fort_hood","triage_transfer"],
			13870:["dealey","press_camera"],
			13920:["dealey","approach_bike"]
		})
	for tick in 30000:
		await physics_frame
		var pos: Vector3=car.position
		var north: float=world.position.z-pos.z
		var vv: float=car.pace()
		var centre: Vector3=world.position+road.at_north(north)
		var ahead: Vector3=world.position+road.at_north(north+10)
		var dir: Vector3=(ahead-centre).normalized()
		var bias: float=3.5/maxf(absf(dir.z),.5)
		var drift: float=(pos.x-centre.x-bias)*absf(dir.z)
		var distance: float=pos.distance_to(previous)
		traveled+=distance
		previous=pos
		max_drift=maxf(max_drift,absf(drift))
		if waco_seen<0 and world.sectors.loaded.has("waco_bridge"):
			var coach=world.sectors.loaded.waco_bridge.get_node_or_null("exchange_coach")
			if coach and not coach.get_meta("placeholder_pending",true):
				waco_seen=tick
				print("Coach attached at north ",north," tick ",tick)
		if last_cell!=world.cell or tick%600==0:
			print("Tick ",tick," north ",north," speed ",vv," drift ",drift," hp ",car.hp," chunk ",world.cell," active ",world.chunks.size())
			last_cell=world.cell
		if tick%6==0:
			out.store_line("%d,%.2f,%.3f,%.3f,%.3f,%.2f,%.3f,%d,%d,%d" % [tick,north,pos.x,pos.y,pos.z,3.6*vv,drift,world.chunks.size(),car.hp,world.cell])
		# Exposure resets exactly once per 12 s in the Glowing Metroplex.
		# Inside the buggy, the hull takes this point of radiation damage.
		var director=world.director
		if director.current=="metro" and exposure>=11.98 and director.exposure==0.0 and car.impact_wait==0:
			print("Metro radiation ",tick," exposure ",exposure," hp ",car.hp," expected ",expected_hp-1)
			expected_hp-=1
		exposure=director.exposure
		if car.hp<expected_hp:
			var attackers:=0
			var live=world.encounters.threats
			for enemy in live.get("nukees",[])+live.get("dealey",[]):
				if not is_instance_valid(enemy) or not game.targets.has(enemy):
					continue
				var separation: float=enemy.position.distance_to(car.position)
				var cooldown: int=enemy.get_node("Brain").cooldown
				print("Threat ",enemy.name," range ",separation," cooldown ",cooldown," contacts ",car.get_contact_count())
				if separation<3.85 and cooldown==64 and car.get_contact_count()==0:
					attackers+=1
			if car.hp==expected_hp-4*attackers:
				print("Hostile attack tick ",tick," damage ",4*attackers)
				expected_hp=car.hp
		if world.sectors.failed or not world.chunks.has(world.cell):
			printerr("Missing road or failed sector at ",north)
			break
		if not contacts.is_empty() or absf(drift)>3.4 or distance>1. or absf(pos.y-centre.y)>2.0 or world.chunks.size()>5 or car.hp!=expected_hp:
			printerr("Road test stopped ",tick," ",pos," north ",north," drift ",drift," delta ",distance," y ",pos.y-centre.y," chunks ",world.chunks.size()," hp ",car.hp)
			break
		for key in sites:
			if north<key or reached.has(key):
				continue
			var sec=world.sectors.loaded.get(sites[key][0])
			var body=sec.get_node_or_null(sites[key][1]) if sec else null
			var mounted: bool=body!=null and not body.get_meta("placeholder_pending",true)
			mounted=mounted and body.get_meta("resolved_path","")!="" and body.get_meta("resolved_path")==body.get_meta("mesh_path","")
			var pending: bool=body!=null and body.get_meta("placeholder_pending",false) and body.get_meta("resolved_path","")==""
			var expected: String=sites[key][0]+"_"+sites[key][1]
			reached[key]=(pending if fallback else mounted) and body.get_meta("instance_id","")==expected \
				and Iron.verify(sites[key][0],sec,[],"0" if fallback else "1")
			print("At ",key," mesh ",sites[key][1]," mounted ",mounted," pending ",pending," verified ",reached[key])
		if north>=finish:
			car.drive(Vector2.ZERO,true)
			print("Distance ",traveled," m max lane error ",max_drift," ticks ",tick," ",reached)
			await desk.close()
			quit(0 if reached.size()==sites.size() and not reached.values().has(false) else 1)
			return
		var look: float=clampf(vv*.78,7.,16.)
		var aim: Vector3=world.position+road.at_north(north+look*absf(dir.z))+Vector3.RIGHT*bias
		var heading: Vector3=car.global_basis.inverse()*(aim-pos)
		var deflection: float=atan2(heading.x,heading.z)
		var steer: float=clampf(deflection*lerpf(2.5,4.5,clampf(vv/18,0,1)),-1,1)
		var speed_limit:=18.
		car.drive(Vector2(steer,clampf((speed_limit-vv)*.22,-.6,.82)))
	await desk.close()
	quit(1)
