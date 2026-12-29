extends "stockroom.gd"


const FURNITURE := {
	"desk":["camera","lamp","card"], "chair":[], "stool":[],
	"dispatch":["envelopes"], "absent":[], "sealed":[], "floor":[]
}

func run() -> void:
	if not await load_stockroom():
		printerr("Stream failed")
		quit(1)
		return
	var player=game.player
	for key in FURNITURE:
		var anchor=sector.get_node("roll_"+key)
		check_part(anchor)
		for prop in FURNITURE[key]:
			check_part(sector.get_node("roll_"+prop),anchor)
	print("Booking area ",count," bodies, ",triangles," triangles, ",checks," supports, ",max_gap," m max gap, ",max_texture," px, ",clearance," m clearance")
	if count!=11 or max_gap>.015 or clearance<7 or max_texture>2048:
		good=false
	var camera=sector.get_node("roll_camera")
	var chair=sector.get_node("roll_chair")
	var lens: Vector3=camera.global_transform*Vector3(-.077,.127,.201)
	var point: Vector3=chair.global_position+Vector3.UP*.88
	var ray=game.ray(lens,point,[camera.get_rid()])
	var yaw_error=rad_to_deg((Vector3(1,0,1)*(point-lens)).angle_to(camera.global_basis.z))
	var front=(-chair.global_basis.z).dot((lens-point).slide(Vector3.UP).normalized())
	print("Booking lens ",ray.get("collider")," yaw error ",yaw_error," seat facing ",front)
	if ray.get("collider")!=chair or yaw_error>.1 or front<.99:good=false
	# Approach from the street. Walk around the booth to find the opened drawer.
	# A fourth field marks a required in-range aim check.
	var route=[[-5,34],[-5,2],[-5,-24],[-16,-30],[-17.4,-30,"navarro_19"],
		[-18,-32.2],[-20.7,-32],[-20.7,-30,"navarro_19",true],[-20.7,-27.8],
		[-23.26,-27.5,"roll_camera"],[-22.12,-27.43],[-22.12,-24.15],[-25.47,-24],
		[-27.4,-24.1,"roll_chair"],[-28.6,-26.0],[-28.45,-31.81],
		[-25.45,-31.66],[-22.28,-31.73,"roll_dispatch"],[-22.05,-34.23,"roll_absent"],
		[-17.1,-34.11],[-5,-33],[-5,12],[-5,39]]
	for p in route:
		var spot=sector.to_global(Vector3(p[0],0,p[1]))
		if not await walk(Vector2(spot.x,spot.z),null,true):
			printerr("Blocked ",p)
			good=false
			break
		if p.size()>2:
			var subject=sector.get_node(p[2])
			var target=subject.global_position+Vector3.UP*{"navarro_19":1.29,"roll_camera":.33,"roll_dispatch":1.39,"roll_absent":.93,"roll_chair":.69}[p[2]]
			player.camera.look_at(target)
			var hit=game.ray(player.camera.global_position,target,[player.get_rid()])
			if hit.get("collider")!=subject:
				printerr("Sightline ",p," hit ",hit.get("collider"))
				good=false
			elif p.size()>3 and game.aim(3.5)!=subject:
				printerr("Actor targeting ",p)
				good=false
			else:
				print("Sightline ",p," ",subject.name)
			player.camera.rotation=Vector3.ZERO
	var old=game.saves.deltas.changes()
	var saved=JSON.stringify(game.saves.snapshot(),"",true,true)
	if not game.saves.restore(saved) or not await stream() or game.saves.deltas.changes()!=old:
		printerr("Restore failed")
		good=false
	for key in FURNITURE:
		for piece in [key]+FURNITURE[key]:
			var part=sector.get_node_or_null("roll_"+piece)
			if not part or part.get_meta("placeholder_pending",true) or part.get_meta("instance_id")!="stockyards_roll_"+piece:
				good=false
	print("Stockyards Navarro ",good," steps ",steps)
	quit(0 if good else 1)
