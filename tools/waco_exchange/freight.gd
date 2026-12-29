extends "stockroom.gd"


# Harkins keeps the inspection case by the order phone, beneath the old parts sign.
# Requires the local, pre-imported inventory. The two cans are static dressing.
const FURNITURE := {
	"desk":["sample","dossier","phone"], "chair":[], "orders":["reserve"], "consignment":[]
}
const TARGETS := {
	"harkins_13":1.29,"brass_sign":.85,"freight_sample":.163,
	"freight_dossier":-.012,"freight_reserve":.163,"freight_phone":.182
}

func run() -> void:
	if not await load_stockroom():
		printerr("Stream failed")
		quit(1)
		return
	var player=game.player
	for key in FURNITURE:
		var anchor=sector.get_node("freight_"+key)
		check_part(anchor)
		for prop in FURNITURE[key]:
			check_part(sector.get_node("freight_"+prop),anchor)
	print("Freight desk ",count," bodies, ",triangles," triangles, ",checks," supports, ",max_gap," m max gap, ",max_texture," px, ",clearance," m clearance")
	if count!=8 or max_gap>.025 or clearance<4.0 or max_texture>2048:
		good=false
	var sample=sector.get_node("freight_sample")
	var reserve=sector.get_node("freight_reserve")
	for item in [sample,reserve]:
		if item.get_meta("ls_tag")!="LS-5FD0FA4436" or item.global_basis.z.dot(Vector3.LEFT)<.8:
			printerr("Inspection case turned away from the market ",item.name)
			good=false
	var case_model=sample.find_children("*","MeshInstance3D",true,false)
	var second=reserve.find_children("*","MeshInstance3D",true,false)
	if case_model.size()!=1 or second.size()!=1 or case_model[0].mesh!=second[0].mesh:
		printerr("Cases did not reuse the source mesh")
		good=false
	# Visit Victor, follow the cases through the receiving aisle, walk round to
	# the chair, then return through the breaker yard side of the shop.
	# A fourth field marks a required in-range aim check.
	var route=[
		[-5,34],[-5,21],[-1,14],[6.3,8],
		[7.4,6,"harkins_13"],[8,4],[10.8,4],[10.8,6,"harkins_13",true],
		[10.8,7.6,"freight_sample"],[16.5,7.1,"brass_sign"],[20.4,6.9,"freight_reserve"],[22.51,6.12,"freight_dossier"],
		[22.49,5.25,"freight_sample"],[22.55,3.65],[24.68,3.9],[24.77,5.14,"freight_phone"],
		[24.69,3.9],[22.5,3.66],[22.5,5.41],[22.55,7.66,"freight_phone"],
		[23.87,8.45,"freight_reserve"],[22.6,8.31],[20.6,7.5],[14.2,4.5,"harkins_13"],
		[8.2,3.7],[4.1,8.54],[-5,17],[-5,37]
	]
	for p in route:
		var spot=sector.to_global(Vector3(p[0],0,p[1]))
		if not await walk(Vector2(spot.x,spot.z),null,true):
			printerr("Blocked ",p)
			good=false
			break
		if p.size()>2:
			var subject=sector.get_node(p[2])
			var target=subject.global_position+Vector3.UP*TARGETS[p[2]]
			player.camera.look_at(target)
			# The case file is paper-thin and intentionally shares the desk's hit surface.
			if p[2]=="freight_dossier":
				subject=sector.get_node("freight_desk")
			var hit=game.ray(player.camera.global_position,target,[player.get_rid()])
			if hit.get("collider")!=subject:
				printerr("Sightline ",p," hit ",hit.get("collider"))
				good=false
			elif (p.size()>3 or target.distance_to(player.camera.global_position)<3.4) and game.aim(3.5)!=subject:
				printerr("Targeting ",p)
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
			var part=sector.get_node_or_null("freight_"+piece)
			if not part or part.get_meta("placeholder_pending",true) or part.get_meta("instance_id")!="stockyards_freight_"+piece:
				good=false
	print("Stockyards Harkins ",good," steps ",steps)
	quit(0 if good else 1)
