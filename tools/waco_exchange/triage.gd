extends "res://tests/brazos_cutout.gd"

const Iron = preload("iron_roles.gd")

# Walk in from the Exchange with the full district present. NORTH_MODELS=1
# requires the privately staged components, including the removable hot plate.
const ROOM := "Room_fort_hood_blast_bunker_03/PermanentShell"
const LOOT := "fort_hood_triage_coil"
const GROUP := {
	"transfer":[], "drawer":["lamp"], "cart":["basin","cleaner"], "chair":[],
	"bench":["coil","tin","transfer_slip"], "files":["folders"],
	"cot":[], "cot_east":[], "effects":[], "bottle":[], "waiting":[]
}
var strict := OS.get_environment("NORTH_MODELS")=="1"
var world
var actor
var sector: Node3D
var shell: Node3D
var triangles := 0
var contacts := 0
var peak_gap := 0.
var min_road := INF
var tables := {}
var models := {}
var seen := {}

func settle() -> bool:
	world.refresh(actor.position)
	for tick in 6400:
		await physics_frame
		if tick<90 or world.sectors.busy() or world.cities.busy() or not actor.is_on_floor():
			continue
		if world.sectors.failed or not world.cities.active.has("waco") or not world.sectors.loaded.has("fort_hood"):
			return false
		sector=world.sectors.loaded.fort_hood
		shell=sector.get_node_or_null(ROOM)
		return shell!=null and sector.has_node("relay_spare") and sector.has_node("refinery_plans_07")
	return false


func support(part: StaticBody3D, pt: Vector3, base: StaticBody3D) -> bool:
	var a:=pt+Vector3.UP*.036
	var b:=pt-Vector3.UP*.036
	var hit: Dictionary=game.ray(a,b,[part.get_rid()])
	if hit.get("collider")!=base:
		printerr("Unexpected support for ",part.name," at ",pt," ",hit.get("collider"))
		return false
	var gap:=absf(hit.position.y-pt.y)
	if base!=shell.get_node("Foundation"):
		var top: PackedVector3Array=tables[base]
		var offset:=INF
		for i in range(0,top.size(),3):
			var p=Geometry3D.segment_intersects_triangle(a,b,top[i],top[i+1],top[i+2])
			if p!=null:
				offset=minf(offset,absf(pt.y-p.y))
		gap=maxf(gap,offset)
	contacts+=1
	peak_gap=maxf(peak_gap,gap)
	if gap>.0249:
		printerr("Contact gap ",part.name," at ",pt," error ",gap)
		return false
	return true


func check_piece(key: String, base: StaticBody3D) -> bool:
	var part:=sector.get_node_or_null("triage_"+key) as StaticBody3D
	if not part or part.get_meta("instance_id","")!="fort_hood_triage_"+key or part.scale!=Vector3.ONE:
		return false
	if part.get_meta("resource_id","")!=("circuitry" if key=="coil" else ""):
		return false
	if strict and (part.get_meta("placeholder_pending") or part.get_meta("resolved_path")!=part.get_meta("mesh_path")):
		return false
	var code: String=part.get_meta("ls_tag")
	if not str(part.get_meta("provider_id","")).begins_with("roblox:"):
		return false
	seen[key]=code
	models[code]=true
	var points:=PackedVector3Array()
	for node: MeshInstance3D in part.get_node("VisualRoot").find_children("*","MeshInstance3D",true,false):
		var mesh: Mesh=node.mesh
		var local:=part.global_transform.affine_inverse()*node.global_transform
		points.append_array(local*mesh.get_faces())
		if part.get_meta("placeholder_pending"):
			continue
		for i in mesh.get_surface_count():
			var mat:=node.get_active_material(i) as BaseMaterial3D
			if not mat or not mat.albedo_texture or mesh.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV]==null:
				return false
			for slot in BaseMaterial3D.TEXTURE_MAX:
				var tex:=mat.get_texture(slot)
				if tex and maxf(tex.get_width(),tex.get_height())>2048:
					return false
	if points.is_empty():
		return false
	triangles+=points.size()/3
	var bounds:=AABB(points[0],Vector3.ZERO)
	for p in points:
		bounds=bounds.expand(p)
	var dims: Array=part.get_meta("fallback_greybox").size
	var size:=Vector3(dims[0],dims[1],dims[2])
	var pivot:=bounds.get_center()
	pivot.y=bounds.position.y
	if pivot.length()>.002 or bounds.size.distance_to(size)>.002:
		printerr("Unexpected bounds ",bounds," vs ",size)
		return false
	# A few source pieces have uneven casters or cloth seams. Inspect the
	# lowest vertices in every quadrant, including the low seam tip.
	var feet:={}
	for p in points:
		var k:=Vector2(signf(p.x),signf(p.z))
		feet[k]=minf(feet.get(k,INF),p.y)
	var samples:={}
	for p in points:
		var k:=Vector2(signf(p.x),signf(p.z))
		if p.y<minf(.024,feet[k]+.0005):
			samples[p]=true
		if key.begins_with("cot") and absf(p.y-.01574)<.0005:
			samples[p]=true
	for p in samples:
		if not support(part,part.global_transform*p,base):
			return false
	if samples.is_empty():
		return false
	if GROUP.has(key):
		for x in [-.49,.49]:
			for z in [-.49,.49]:
				var at:=part.global_transform*Vector3(size.x*x,0,size.z*z)
				if not support(part,at,base) or absf(shell.to_local(at).x)<1.82:
					return false
				at-=world.position
				for lane in world.roads:
					var near: Vector3=lane.curve.get_closest_point(Vector3(at.x,0,at.z))
					min_road=minf(min_road,Vector2(near.x-at.x,near.z-at.z).length()-lane.half)
		if not GROUP[key].is_empty():
			var top:=PackedVector3Array()
			for i in range(0,points.size(),3):
				if minf(points[i].y,minf(points[i+1].y,points[i+2].y))>bounds.end.y-.009:
					for j in 3:
						top.append(part.global_transform*points[i+j])
			tables[part]=top
	var box:=BoxShape3D.new()
	box.size=size-Vector3(.002,minf(.002,size.y*.2),.002)
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=box
	query.exclude=[part.get_rid(),base.get_rid()]
	query.transform=Transform3D(part.global_basis,part.global_position+Vector3.UP*size.y*.5)
	for other in part.get_world_3d().direct_space_state.intersect_shape(query):
		printerr("Overlap ",key," ",other.collider)
		return false
	print("Seated ",key," ",code," at ",part.global_position," contacts ",samples.size())
	return true


func travel(points: Array, indoors:=false) -> bool:
	for pair in points:
		var point:=Vector2(pair[0],pair[1])
		if indoors:
			point+=Vector2(shell.global_position.x,shell.global_position.z)
		if not await walk(point,null,true) or game.hp<=0:
			printerr("Blocked at ",actor.position," on way to ",point)
			return false
		if indoors and absf(actor.position.y-shell.get_node("FloorCenter").global_position.y)>.035:
			return false
	return true


func visible(key: String, height: float) -> bool:
	var part:=sector.get_node("triage_"+key) as StaticBody3D
	var target:=part.global_position+Vector3.UP*height
	var ray: Dictionary=game.ray(actor.camera.global_position,target,[actor.get_rid()])
	print("From ",actor.camera.global_position," to ",key," hit ",ray.get("collider"))
	return ray.get("collider")==part


func recover() -> bool:
	var n: int=game.bag.count("circuitry")
	var part:=sector.get_node("triage_coil") as StaticBody3D
	actor.camera.look_at(part.global_position+Vector3.UP*.12)
	print("Instrument bench ",game.focus())
	if game.aim(3.5)!=part or game.focus()!="Salvage circuitry" or not game.interact():
		return false
	actor.camera.rotation=Vector3.ZERO
	await physics_frame
	var saved: Dictionary=game.saves.deltas.changes()
	return game.bag.count("circuitry")==n+1 and not sector.has_node("triage_coil") and saved.get("fort_hood",{}).get(LOOT,{}).get("kind")=="looted"


func reload_ward() -> bool:
	var n: int=game.bag.count("circuitry")
	var snapshot:=JSON.stringify(game.saves.snapshot(),"",true,true)
	var saved: Dictionary=game.saves.deltas.changes()
	if not game.saves.restore(snapshot) or not await settle():
		return false
	if game.saves.deltas.changes()!=saved or game.bag.count("circuitry")!=n or sector.has_node("triage_coil") \
			or not Iron.verify("fort_hood",sector,[LOOT]):
		return false
	for key in seen:
		if key=="coil":
			continue
		var part:=sector.get_node_or_null("triage_"+key)
		if not part or part.get_meta("ls_tag")!=seen[key] or (strict and part.get_meta("placeholder_pending")):
			return false
	print("After restore ",seen.size()-1," placements, coil absent, circuitry ",n)
	return true


func route() -> bool:
	# Begin at the west lip of the Iron Exchange. The road mask beside the
	# radar runs into a wall, so take the diagonal across the apron instead.
	actor.position=world.sectors.location("waco_bridge",[17.63,.7,-212.05])
	actor.velocity=Vector3.ZERO
	actor.move(Vector2.ZERO)
	if not await settle() or not world.wayside.active.has(16) or not Iron.verify("fort_hood",sector):
		return false
	for key in GROUP:
		if not check_piece(key,shell.get_node("Foundation")):
			printerr("Bad floor placement ",key)
			return false
		for child in GROUP[key]:
			if not check_piece(child,sector.get_node("triage_"+key)):
				printerr("Bad tabletop placement ",child)
				return false
	print("East room floor ",shell.get_node("FloorCenter").global_position," placements ",seen.size()," models ",models.size()," triangles ",triangles," samples ",contacts," max gap ",peak_gap," min road clearance ",min_road)
	if seen.size()!=18 or models.size()!=17 or min_road<10.:
		return false
	if not await travel([[-42,-2155],[-42,-2174],[-12,-2202],[26,-2222],[42,-2258],[59,-2270],[59,-2284]]):
		return false
	if not await travel([[0,5.6]],true) or not visible("transfer",.96) or not visible("cot",.17) or not visible("coil",.12):
		return false
	if not await travel([[-1.65,2.2],[-1.65,0],[-2.42,-1.8]],true) or not await recover():
		return false
	if not await travel([[-4.75,-1.76],[-5.25,-3.4],[-5.25,-4.65],[-1.33,-4.65],[0,-5],[3.05,-5.55],[6.96,-5.25],[7,0],[4.7,.44],[2,.31],[.8,.1],[.8,3],[0,5]],true):
		return false
	if not await travel([[59,-2282],[59,-2270]]) or not await reload_ward():
		return false
	# Walk in again, confirm that the same interaction ray now reaches only the bench.
	if not await travel([[59,-2284],[59,-2287],[59,-2293],[56.58,-2293.8]]):
		return false
	if not visible("bench",.82):
		return false
	return await travel([[59,-2293],[59,-2287],[59,-2270],[42,-2262],[29,-2275]])


func run() -> void:
	if OS.has_environment("BRAZOS_TRACE"):
		trace=FileAccess.open(OS.get_environment("BRAZOS_TRACE"),FileAccess.WRITE)
		trace.store_line("physics_tick,mode,x,y,z")
	# Waco has no desk destination. Enter the game through Austin first,
	# then place the local walk at the existing Exchange approach.
	var desk := preload("../asset-pipeline/metroplex/checks/arrival.gd").new()
	if not await desk.open(self) or not await desk.land("capitol"):
		printerr("Travel desk unavailable")
		await desk.close()
		quit(1)
		return
	game=desk.host.game
	world=game.corridor
	actor=game.player
	for child in actor.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode=Node.PROCESS_MODE_DISABLED
	var good:=await route()
	if trace:
		trace.close()
	print("Connally east triage ",good," strict ",strict," walk ticks ",steps)
	await desk.close()
	quit(0 if good else 1)
