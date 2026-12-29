extends "res://tests/brazos_cutout.gd"

var world
var plaza
var player
var center
var excluded=[]
var ok=true
var hits=[]

func point(x:float,z:float,h:=0.0) -> Vector3:
	return world.sectors.location("nukees",[x,h,z])

func load_site():
	print("Plaza foundation and approaches")
	var zone=load("res://main.tscn").instantiate()
	root.add_child(zone)
	for i in 15:await physics_frame
	game=zone.get_node("Game")
	player=game.player
	for child in player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	world=game.corridor
	center=point(0,0)
	player.position=point(-18,15.3,.9)
	player.move(Vector2.ZERO)
	player.velocity=Vector3.ZERO
	world.refresh(player.position)
	for i in 6400:
		await physics_frame
		if i>80 and world.sectors.loaded.has("nukees") and not world.sectors.busy() and player.is_on_floor():
			break
	if not world.sectors.loaded.has("nukees") or world.sectors.busy() or not player.is_on_floor():
		printerr("Failed to load area")
		return false
	plaza=world.sectors.loaded.nukees
	excluded=[player.get_rid(),game.car.get_rid()]
	for body in plaza.get_children():
		if body is CollisionObject3D:excluded.append(body.get_rid())
	for foe in game.targets:
		if is_instance_valid(foe):excluded.append(foe.get_rid())
	print("READY ",center," tick ",Engine.get_physics_frames()," living threats ",world.encounters.threats.get("nukees",[]).size())
	return true

func ground_gap(at):
	var hit=game.ray(at+Vector3.UP*12,at-Vector3.UP*12,excluded)
	if hit.is_empty():
		printerr("No ground ",at)
		ok=false
		return INF
	return at.y-hit.position.y

func survey():
	for body in plaza.get_children():
		if not body is StaticBody3D or body.get_meta("asset_tag","")=="prop.fuel_pump_row" or body.global_position.distance_to(center)>208:continue
		var size=body.get_meta("fallback_greybox").size
		var n=ceili(size[0])
		var m=ceili(size[2])
		var low=INF
		var high=-INF
		var worst=null
		var tag=body.get_meta("asset_tag")
		var front=[]
		for i in n+1:
			for j in m+1:
				var p=Vector3((float(i)/n-.5)*size[0],0,(float(j)/m-.5)*size[2])
				var err=ground_gap(body.to_global(p))
				if err>high:worst=p
				low=minf(low,err)
				high=maxf(high,err)
		if tag=="landmark.chop_shop":
			for x in [-3.8,3.8]:front.append(ground_gap(body.to_global(Vector3(x,-.2,11.55))))
		if tag=="landmark.red_rocket":
			for x in [-5,0,5]:front.append(ground_gap(body.to_global(Vector3(x,.1,5.16))))
			for x in [-10,6]:
				front.append(ground_gap(body.to_global(Vector3(x,2.65-3.175*cos(deg_to_rad(16.0)),12))))
		if tag=="vehicle.comanche_buggy":
			for x in [-1,1]:
				for z in [-1.38,1.38]:front.append(ground_gap(body.to_global(Vector3(x,-.03,z))))
		if tag=="landmark.travel_store":
			for x in [-17,0,17]:front.append(ground_gap(body.to_global(Vector3(x,0,27.5))))
		var center_gap=ground_gap(body.global_position)
		# The four roller fronts sit 200 mm below the base. Test the supporting slab.
		if tag=="landmark.chop_shop" and maxf(high,-low)>.03:ok=false
		if body.name in ["travel_store_125","thunderdome_126","thunderdome_127"] and maxf(high,-low)>.01:ok=false
		if body.name in ["cutter_rawls_130","bike_129","atomic_v8_128"] and maxf(high,-low)>.025:ok=false
		print("BODY %s y=%.4f center=%.4f range=[%.4f,%.4f] worst=%s pending=%s front/wheels=%s" % [body.name,body.global_position.y,center_gap,low,high,worst,body.get_meta("placeholder_pending"),front])
	for actor in world.encounters.threats.get("nukees",[]):
		if is_instance_valid(actor):print("Threat ",actor.name," at ",actor.global_position-center," support ",ground_gap(actor.global_position)," standing ",actor.is_on_floor())

func actual_use(name):
	var body=plaza.get_node(name)
	var size=body.get_meta("fallback_greybox").size
	var p=body.to_local(player.camera.global_position)
	var target=body.to_global(Vector3(clampf(p.x,-size[0]*.5+.05,size[0]*.5-.05),clampf(p.y,.05,size[1]-.05),clampf(p.z,-size[2]*.5+.05,size[2]*.5-.05)))
	player.camera.look_at(target)
	var aimed=game.aim(3.5)==body
	var hint=game.focus()
	var using=false
	if aimed:using=game.interact()
	print("USE ",name," at ",player.position-center," aim=",aimed," hint='",hint,"' used=",using," lip_above_eyes=",body.global_position.y-player.camera.global_position.y)
	player.camera.rotation=Vector3.ZERO
	if name=="rubber":
		if not using or hint!="Salvage rubber":ok=false
	elif not aimed or using or not hint.is_empty():ok=false

func feet():
	actual_use("rubber")
	var route=[
		[-5,14],[28,14],[38,12],[38,-25],
		[34,-25.8,"cutter_rawls_130"],[36.6,-27],[36.6,-32,"bike_129"],
		[36.6,-36],[31.7,-36,"atomic_v8_128"],[31.7,-39],
		[26.7,-39,"comanche_buggy_134"],[26.7,-31],[21.7,-31],
		[21.7,-35,"comanche_buggy_133"],[21.8,-40],[21,-47.3,"red_rocket_132"],
		[26,-47.3,"red_rocket_132"],[31,-47.3,"red_rocket_132"],[37,-47],[37,-61.9]]
	for bay in 4:
		for dx in [-3.8,3.8]:route.append([48.+18.*bay+dx,-61.9,"chop_shop_"+str(121+bay)])
	route.append_array([
		[121,-61.9],[129,-61.9],[130,-58,"travel_store_125"],[130,-33,"travel_store_125"],
		[130,-7,"travel_store_125"],[130,-2.9],[133,-2.9,"travel_store_125"],
		[141,-2.9,"travel_store_125"],[152,-2.9,"travel_store_125"],[170,-2.9,"travel_store_125"],
		[163.7,3],[163.7,19,"thunderdome_127"],
		[137,19,"thunderdome_126"],[137,1],[124,1],[124,14],[115,14],[70,14],
		[37,14],[36,22.5],[32,22.5,"nukees_beaver_sign_00"],[30,15],[3,15],[-5,20]])
	for p in route:
		var at=point(p[0],p[1])
		if not await walk(Vector2(at.x,at.z),null,true):
			printerr("WALK FAILED to ",p," from ",player.position-center)
			ok=false
			break
		if p.size()>2:actual_use(p[2])
	print("WALK end hp=",game.hp," steps=",steps," OK ",ok)
	return ok

func contact(obstacle):
	if obstacle is StaticBody3D and obstacle.has_meta("asset_tag"):
		hits.append(str(obstacle.name))

func parking():
	var space=game.car.space
	for row in [[-5,20,0],[37,-32,0],[38,-48,0],[26,-45,1.57],[49,-58,0],[68,-58,0],[84,-58,0],[104,-58,0],[125,-32,0],[152,0,1.57],[137,12,0]]:
		var at=point(row[0],row[1],.6)
		var floor_pose=space.footing(at,row[2])
		var clear=floor_pose!=null and space.open(floor_pose)
		print("PARK ",row," footing=",floor_pose!=null," clear=",clear)
		if not clear:ok=false

func attack_only(hp:int) -> bool:
	var car=game.car
	var attackers:=0
	for enemy in world.encounters.threats.get("nukees",[]):
		if not is_instance_valid(enemy) or not game.targets.has(enemy):
			continue
		if enemy.position.distance_to(car.position)<3.85 and enemy.get_node("Brain").cooldown==64:
			attackers+=1
	print("Hull change ",hp-car.hp," nearby attackers ",attackers," contacts ",car.get_contact_count())
	return attackers>0 and hp-car.hp==attackers*4 and car.get_contact_count()==0

func cross(x0:float,z:float,x1:float):
	var car=game.car
	player.position=car.position+Vector3(1.6,-.52,0)
	if not car.enter_vehicle():
		printerr("Could not enter car")
		return false
	var heading=signf(x1-x0)
	car.position=point(x0,z,.74)
	car.rotation=Vector3(0,PI*.5*heading,0)
	car.linear_velocity=Vector3.ZERO
	car.angular_velocity=Vector3.ZERO
	var hp=car.hp
	var expected=hp
	var invalid_hit=false
	hits.clear()
	var drift=0.
	var air=0
	var peak=0.
	for tick in 1850:
		await physics_frame
		if car.hp<expected:
			if not attack_only(expected):invalid_hit=true
			expected=car.hp
		var pos=car.position-center
		if (pos.x-x1)*heading>=0:break
		drift=maxf(drift,absf(pos.z-z))
		peak=maxf(peak,absf(car.linear_velocity.y))
		var tires=0
		for wheel in car.wheels:
			if wheel.grounded:tires+=1
		if tick>60 and tires==0:air+=1
		var vec=car.global_basis.inverse()*Vector3(heading*6,0,z-pos.z)
		var steer=clampf(atan2(vec.x,vec.z)*2.5,-1.,1.)
		var speed=8.5 if absf(x1-pos.x)>12 else 5.
		car.drive(Vector2(steer,clampf((speed-car.pace())*.2,-.5,.8)))
	car.drive(Vector2.ZERO,true)
	for tick in 240:
		await physics_frame
		if car.linear_velocity.length()<.5:break
	var stop=car.position-center
	var exited=car.exit_vehicle()
	var passed=(stop.x-x1)*heading>=0 and drift<1.25 and air==0 and expected==car.hp and not invalid_hit and hits.is_empty() and exited
	print("CAR ",x0," -> ",x1," z=",z," end=",stop," drift=",drift," airborne_frames=",air," peak_vertical=",peak," hp_loss=",hp-car.hp," hits=",hits," exit=",exited," pass=",passed)
	for tick in 30:await physics_frame
	return passed


# Deliberately try to walk under each sealed static body from an open approach.
func closed(name,x,z,dx,dz,border):
	var shell=plaza.get_node(name)
	player.move(Vector2.ZERO)
	player.position=point(x,z,.75)
	player.rotation=Vector3.ZERO
	player.camera.rotation=Vector3.ZERO
	player.velocity=Vector3.ZERO
	for tick in 42:await physics_frame
	var heading=Vector2(dx,dz)
	var crossed=false
	var contacted=false
	player.move(heading)
	var depth=-10.
	for tick in 85:
		player.move(heading)
		await physics_frame
		var relative=player.global_position-center
		var actual=Vector2(relative.x,relative.z).dot(heading)-border
		depth=maxf(depth,actual)
		if actual>.12:crossed=true
		for i in player.get_slide_collision_count():
			if player.get_slide_collision(i).get_collider()==shell:contacted=true
	player.move(Vector2.ZERO)
	print("SEALED ",name," from ",Vector2(x,z)," deepest center inside (m)=",depth," touched=",contacted," underneath=",crossed," body_floor_above_eyes=",shell.global_position.y-player.camera.global_position.y)
	if crossed or not contacted:ok=false

func exits():
	# Span each transition to the unmodified terrain using the live four wheel fit and chassis checks.
	for spec in [[115.5,-51.,115.5,-142.],[152.,2.,152.,102.],[125.,1.,235.,1.],[122.,-62.,235.,-62.],[178.,-61.,178.,82.],[34.,-91.,171.,-91.],[128.,49.,194.,49.]]:
		var a=Vector2(spec[0],spec[1])
		var b=Vector2(spec[2],spec[3])
		var count=ceili(a.distance_to(b)*2.)
		var heading=atan2(b.x-a.x,b.y-a.y)
		var missing=0
		var blocked=0
		var steep=0.
		var worst=a
		var start_gap=null
		for i in count+1:
			var q=a.lerp(b,float(i)/count)
			var at=point(q.x,q.y,.55)
			var hit=game.ray(at+Vector3.UP*3.,at-Vector3.UP*3.,excluded)
			if not hit.is_empty():
				var angle=rad_to_deg(acos(clampf(hit.normal.y,-1.,1.)))
				if angle>steep:
					steep=angle
					worst=q
			var fit=game.car.space.footing(at,heading)
			if fit==null:
				missing+=1
				if start_gap==null:start_gap=q
			elif not game.car.space.open(fit):
				blocked+=1
				if start_gap==null:start_gap=q
		print("EXIT ",a," to ",b," samples=",count+1," missing=",missing," blocked=",blocked," steepest=",steep," at ",worst," first fail=",start_gap)
		if blocked or missing:ok=false

func run():
	if not await load_site():
		quit(1)
		return
	survey()
	parking()
	exits()
	await feet()
	game.car.body_entered.connect(contact)
	for route in [[0,6,119],[-27,-61,121],[124,-18,-8],[124,1,225],[123,-62,226]]:
		if not await cross(route[0],route[1],route[2]):ok=false
	for dz in [-57,-32,-7]:
		await closed("travel_store_125",129.7,dz,1,0,132.)
	for dx in [133,141,152,169]:
		await closed("travel_store_125",dx,-2.5,0,-1,4.5)
	for bay in 4:
		for dx in [-3.8,3.8]:
			await closed("chop_shop_"+str(121+bay),48.+18.*bay+dx,-61.5,0,-1,63.5)
	for dx in [21,26,31]:
		await closed("red_rocket_132",dx,-47,0,-1,49.)
	print("Plaza walk, parking, vehicle approaches and sealed fronts ",ok)
	quit(0 if ok else 1)
