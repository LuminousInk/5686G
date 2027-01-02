extends "res://world/look/place_look.gd"
# The open road: every mile that no place has claimed. The same sky, ground and asphalt as the places, in six moods,
# one for each region biome_director.gd knows. Nothing is moved: the road, the rocks and every tree stand where they stood.

const Plan = preload("res://world/cities/plan.gd")
const MOODS := {
	"iron":{"sky":"sky_front","sun_at":Vector3(-.68,.40,.62),"sun":Vector3(.92,.74,.52),"cast":Vector3(1.,.945,.85),"exposure":1.66,"saturation":.95,"lift":1.3,"haze":Color(.63,.60,.55),"thick":.00085,"burn":Vector3(1.02,.90,.76),"straw":Vector3(.40,.315,.165)},
	"blacktop":{"sky":"sky_late","sun":Vector3(.92,.70,.46),"cast":Vector3(1.01,.99,.94),"exposure":1.74,"saturation":.95,"lift":1.5,"haze":Color(.62,.59,.53),"thick":.00095,"burn":Vector3(.84,.79,.70),"straw":Vector3(.44,.36,.20)},
	"chalk":{"sky":"sky_late","sun":Vector3(.90,.74,.50),"cast":Vector3(.99,1.,.94),"exposure":1.64,"saturation":.94,"lift":1.4,"haze":Color(.65,.64,.57),"thick":.0011,"burn":Vector3(1.20,1.14,1.00),"straw":Vector3(.42,.37,.22)},
	"metro":{"sky":"sky_late","sun":Vector3(.84,.78,.46),"cast":Vector3(.90,1.02,.72),"exposure":1.78,"saturation":.95,"lift":2.0,"haze":Color(.55,.61,.42),"thick":.0021,"burn":Vector3(.74,.76,.60),"straw":Vector3(.31,.31,.17)},
	"scorch":{"sky":"sky_late","sun":Vector3(.95,.66,.38),"cast":Vector3(1.06,.95,.82),"exposure":1.80,"saturation":1.,"lift":1.4,"haze":Color(.61,.49,.37),"thick":.0015,"burn":Vector3(.66,.56,.46),"straw":Vector3(.34,.25,.13)},
	"hollow":{"sky":"sky_late","sun":Vector3(.92,.66,.42),"cast":Vector3(1.05,.94,.90),"exposure":1.75,"saturation":1.02,"lift":1.4,"haze":Color(.66,.55,.51),"thick":.0015,"burn":Vector3(.98,.80,.68),"straw":Vector3(.40,.27,.15)}}
# Eden keeps the sky it has.
const EDEN := Vector2(-722,5409)
const CELL := 24.	# grass grows in squares this wide round the player
const LEAFY := [0.,58.,96.]	# crowns nearer than this are drawn as leaves, for each level
const LEAF_CELL := 64.
const STOPS := "res://world/look/maps/stops.glb"
const Stop = preload("res://world/look/stop_works.gd")
const Verge = preload("res://world/look/verge_works.gd")
var mood := ""
# Everything here is kept by instance id. The road is freed mile by mile, and a freed node makes a bad key.
var tended := {}	# id: [node, what it wore]
var miles := {}	# id: a mile of road already seen to
var beds := {}	# grass, by square
var groves := {}	# leaves, by square
var crowns := {}	# every crown the road has laid, by square
var built := {}	# id: what has been modelled of a stop by the road
var kept := {}	# stops that stand in the owner's own models
var models := {}	# the pieces those are put together from, by name
var stops_failed := false
var verges_failed := false
var verges: Node3D	# what lies beside the road
var laid: Object	# the terrain material that has the ground on it
var stepped := 0


func _init() -> void:
	sector = "country"
	way = ["asphalt",-100.,0.]
	wanted.append_array(["sky_front","sky_late","limestone_a","limestone_n","plaster_a","plaster_n"])
	bare = true
	burn = MOODS.iron.burn
	works_kit = ""
	slack = 2. if phone else 1.


func ready_maps() -> bool:
	for id: String in wanted:
		if maps.has(id):
			continue
		if ResourceLoader.load_threaded_get_status(path(id))==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		maps[id] = ResourceLoader.load_threaded_get(path(id))
		if maps[id]==null:
			push_error("Missing look map "+path(id))
			on = false
			return false
	return true


# open: no place is showing its own.
func tend(at: Vector3, open: bool) -> void:
	if not on or not is_instance_valid(world.daylight) or not is_instance_valid(world.terrain):
		if not tended.is_empty() or laid!=null or not built.is_empty() or is_instance_valid(verges):
			untend()
		return
	if not asked:
		asked = true
		for id: String in wanted:
			ResourceLoader.load_threaded_request(path(id),"Texture2D")
		for kit: String in [STOPS,Verge.KIT]:
			ResourceLoader.load_threaded_request(kit,"PackedScene")
	if not ready_maps():
		return
	stepped += 1
	middle = Vector2(at.x,at.z)
	var next: String = world.director.region(at)
	if middle.distance_to(EDEN)<260.:
		open = false
	if open and (not inside or next!=mood):
		if inside:
			leave()
		wear(next)
		enter()
	elif inside and not open:
		leave()
	if turn<1.:
		ease_in()
	var own_ground: bool = world.look.ground_allowed()
	if own_ground:
		if not grounded:
			tufts(false)
		earth(next)
	elif grounded:
		bare_earth()
	grounded = own_ground
	for mile: Node3D in world.chunks.values():
		if not miles.has(mile.get_instance_id()):
			miles[mile.get_instance_id()] = mile
			for part: GeometryInstance3D in mile.find_children("*","GeometryInstance3D",true,false):
				ahead.append([mile,part,0])
			break
	var until := Time.get_ticks_usec()+(1000000 if world.sectors.budget.travel else 2000)
	while not ahead.is_empty() and Time.get_ticks_usec()<until:
		var job: Array = ahead.pop_front()
		if is_instance_valid(job[1]):
			see_to(job)
	if stepped%5==0:
		model_stops()
	line_road(at)
	if stepped%15==0 and grounded:
		wayside()
	forget()
	adopt()
	hew()
	if grounded:
		grow(at)
	leaf(at)

# One stop at a time, as the road brings them in: a few pieces each, and the same few everywhere.
func model_stops() -> void:
	if stops_failed:
		return
	if models.is_empty():
		if ResourceLoader.load_threaded_get_status(STOPS)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		var packed: PackedScene = ResourceLoader.load_threaded_get(STOPS) as PackedScene
		if packed == null:
			stops_failed = true
			push_error("Missing look stop kit: "+STOPS)
			return
		var kit: Node = packed.instantiate()
		for source: MeshInstance3D in kit.find_children("*","MeshInstance3D",true,false):
			models[String(source.name)] = source.mesh
		kit.free()
		return
	for id: int in built.keys():
		if not is_instance_valid(built[id]):
			built.erase(id)
	for id: int in kept.keys():
		if not is_instance_valid(kept[id]):
			kept.erase(id)
	for number: int in world.wayside.active:
		var anchor: Node3D = world.wayside.active[number]
		var anchor_id := anchor.get_instance_id()
		if Originals.north_road(-float(world.stops[number].z)):
			# Full owner road can be mounted after a distant stop first streamed.
			var previous = built.get(anchor_id)
			if is_instance_valid(previous):
				previous.take_down()
				built.erase(anchor_id)
			kept[anchor_id] = anchor
			continue
		if not built.has(anchor_id) and not kept.has(anchor_id):
			if anchor.find_children("*","GeometryInstance3D",true,false).any(Originals.theirs):
				kept[anchor_id] = anchor
				continue
			var stop := Stop.new()
			stop.stand(anchor,world.stops[number],number,maps,models)
			built[anchor.get_instance_id()] = stop
			return


func line_road(at: Vector3) -> void:
	if verges_failed:
		return
	if is_instance_valid(verges) and not verges.is_queued_for_deletion():
		verges.tend(at)
	elif stepped%5==3 and ResourceLoader.load_threaded_get_status(Verge.KIT)!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if leavings.is_empty():
			var packed: PackedScene = ResourceLoader.load_threaded_get(Verge.KIT) as PackedScene
			if packed == null:
				verges_failed = true
				push_error("Missing look verge kit: "+Verge.KIT)
				return
			var kit: Node = packed.instantiate()
			for source: MeshInstance3D in kit.find_children("*","MeshInstance3D",true,false):
				leavings[String(source.name)] = source.mesh
			kit.free()
		verges = Verge.new()
		add_child(verges)
		var smith := Stop.new()
		var mat: ShaderMaterial = smith.coat(maps)
		smith.free()
		verges.setup(world,mat,leavings,func(p: Vector3) -> bool: return Originals.north_road(-p.z) or in_town(Vector2(p.x+world.position.x,p.z+world.position.z)))
var leavings := {}	# the pieces it is laid from


func wear(id: String) -> void:
	mood = id
	var m: Dictionary = MOODS[id]
	sky_map = m.sky
	sun_at = m.get("sun_at",Vector3(-.68,.24,.62))
	sun = m.sun
	cast = m.cast
	exposure = m.exposure
	lift = m.lift
	saturation = m.saturation
	haze = [m.haze,m.thick*(.80 if phone else 1.25)]
	through = .45 if phone else .95	# on phones the far towns came out blue against a brown sky
	phone_sun = [Color(1.,.91,.77),.68]


# ---- the ground, under every place as well: a place lays its own on top

func earth(region: String) -> void:
	var m: Dictionary = MOODS[region]
	if world.terrain.material!=laid:
		# The ground itself has lain there asleep since the land was made: see caliche.gd.
		laid = world.terrain.material
		# A place that got here first keeps its own in the middle of it.
		if not world.look.places.values().any(func(place): return place.soil==laid):
			streets()
		laid.set_shader_param("land",1.)
		burn = m.burn
		tint = m.straw
	elif burn.distance_to(m.burn)<.004 and tint.distance_to(m.straw)<.004 and painted:
		return
	burn = burn.lerp(m.burn,.02)
	tint = tint.lerp(m.straw,.02)
	painted = burn.distance_to(m.burn)<.004 and tint.distance_to(m.straw)<.004
	laid.set_shader_param("land_burn",burn)
	laid.set_shader_param("land_straw",tint)
	for key: String in skins:
		if key.begins_with("road "):
			skins[key].set_shader_parameter("burn",burn)
			skins[key].set_shader_parameter("straw",tint)
var tint := Vector3.ONE
var painted := false


# Another preset keeps the ground, the road and the tufts the game came with.
var grounded := false


func bare_earth() -> void:
	if is_instance_valid(laid):
		laid.set_shader_param("land",0.)
		laid.set_shader_param("gate_area",NOWHERE)
	laid = null
	painted = false
	for id: int in ribbons:
		if is_instance_valid(ribbons[id][0]):
			ribbons[id][0].material_override = ribbons[id][1]
	ribbons.clear()
	for key in beds:
		if is_instance_valid(beds[key]):
			beds[key].queue_free()
	beds.clear()
	tufts(true)


func tufts(shown_: bool) -> void:
	for id: int in tended:
		var part = tended[id][0]
		if is_instance_valid(part) and part.name.begins_with("Prairie_"):
			part.visible = shown_


# The streets as the road has them. A place that lays its own paving hands them back through this.
func streets() -> void:
	if not is_instance_valid(laid):
		if is_instance_valid(world.terrain):
			world.terrain.material.set_shader_param("gate_area",NOWHERE)
		return
	for pair in [["gate_road","asphalt_a"],["gate_road_n","asphalt_n"],["gate_soil","earth_a"],["gate_soil_n","earth_n"]]:
		laid.set_shader_param(pair[0],maps[pair[1]])
	laid.set_shader_param("gate_grime",preload("res://world/look/maps/grime.png"))
	laid.set_shader_param("gate_area",Vector4(0,0,-2.,-1.))
	laid.set_shader_param("gate_wash",1.)


# ---- small stops with no look of their own: a wash, a salvage yard, a mast beyond the fence

const NOT_MINE := ["eden"]	# this has art of its own

func adopt() -> void:
	for id: String in world.sectors.loaded:
		if id in NOT_MINE or world.look.places.has(id) or world.sectors.building.has(id) or world.sectors.pending!=null or not world.sectors.steps.is_empty():
			continue
		var stop: Node3D = world.sectors.loaded[id]
		if adopted.has(stop.get_instance_id()):
			continue
		adopted[stop.get_instance_id()] = stop
		for slot: Node in stop.get_children():
			# The home yard keeps its paint. Only what stands outside its fence is part of the road.
			if slot is Node3D and (id!="boneyard" or Vector2(slot.position.x,slot.position.z).length()>115.):
				waiting.append(slot)
	for i in mini(3,waiting.size()):
		var slot = waiting.pop_back()
		if not is_instance_valid(slot):
			continue
		const Civic = preload("res://world/civic.gd")
		for part: GeometryInstance3D in slot.find_children("*","GeometryInstance3D",true,false):
			if OriginalModels.preserve_model(part):
				continue
			var style = Civic.materials.find_key(part.material_override) if part is MultiMeshInstance3D else null
			if style!=null:
				repaint(part,style)
			else:
				wear_down(part)
var adopted := {}
var waiting := []


# ---- what stands along the road

func note(part: Node, wore: Variant) -> void:
	tended[part.get_instance_id()] = [part,wore]


func swap(part: GeometryInstance3D, mat: Material) -> void:
	note(part,part.material_override)
	part.material_override = mat


var ahead := []	# what stands along the miles just laid, still to be seen to


# A mile, one thing on it, and how many of its crowns are already filed.
func see_to(job: Array) -> void:
	var mile: Node3D = job[0]
	var part: GeometryInstance3D = job[1]
	if OriginalModels.preserve_model(part):
		return
	if part.name=="OakSavanna":
		if job[2]==0:
			part.material_override.set_shader_parameter("crowns_from",LEAFY[world.look.fill])
			note(part,null)
		var rows: PackedFloat32Array = part.get_meta("crowns",PackedFloat32Array())
		var stop := mini(job[2]+1500,rows.size())
		for i in range(job[2],stop,5):
			var p := Vector3(rows[i],rows[i+1],rows[i+2])+mile.global_position
			var key := Vector2i(floori(p.x/LEAF_CELL),floori(p.z/LEAF_CELL))
			if not crowns.has(key):
				crowns[key] = []
			elif groves.has(key):
				# The next mile adds to a square already drawn: draw it again.
				groves[key].queue_free()
				groves.erase(key)
			crowns[key].append([mile,p,rows[i+3],rows[i+4]])
		if stop<rows.size():
			job[2] = stop
			ahead.push_front(job)
	elif part.name.begins_with("Prairie_"):
		# The road's own tufts make way where this look grows its grass.
		var cell_ := String(part.name).split("_")
		var spot := Vector2(int(cell_[1])*80.+40.-world.relief.depot.x,int(cell_[2])*80.+40.-world.relief.depot.z)
		if not in_town(spot):
			note(part,null)
			part.visible = not grounded
	elif part.get_parent().name=="Escarpments":
		swap(part,rock())
		rough.append(part)
	elif not part.get_parent().name.contains("Pavement") and (part is MeshInstance3D or part is Label3D):
		# Sign gantries, bridge rails and girders.
		wear_down(part)


# Flat paint becomes old paint, in a way that can be taken back.
func wear_down(part: GeometryInstance3D) -> void:
	if OriginalModels.preserve_model(part):
		return
	if part is Label3D:
		note(part,[part.shaded,part.modulate])
		part.shaded = true
		part.modulate *= Color(.60,.56,.48)
		return
	var own := part.material_override
	var each := []
	if part is MeshInstance3D and part.mesh!=null:
		for i in part.mesh.get_surface_count():
			each.append(part.get_surface_override_material(i))
	elif not (part is MultiMeshInstance3D and own is StandardMaterial3D):
		return
	weather(part)
	note(part,[own,each])


# One mile's stones at a time, on a worker. On Low they keep their flat sides.
func hew() -> void:
	if hewing!=null:
		if not WorkerThreadPool.is_task_completed(hewing[1].task):
			return
		WorkerThreadPool.wait_for_task_completion(hewing[1].task)
		if is_instance_valid(hewing[0]) and tended.has(hewing[0].get_instance_id()):
			hewn[hewing[0].get_instance_id()] = [hewing[0],hewing[0].mesh]
			hewing[0].mesh = hewing[1].mesh()
			odd += hewing[1].odd
			furthest = maxf(furthest,hewing[1].furthest)
		hewing = null
		return
	if world.look.fill==0 or rough.is_empty():
		return
	var part = rough.pop_front()
	if not is_instance_valid(part):
		return
	if part is MultiMeshInstance3D:
		if splinter==null:
			splinter = Hewer.new(part.multimesh.mesh).chip()
		hewn[part.get_instance_id()] = [part,part.multimesh.mesh]
		part.multimesh.mesh = splinter
	elif part is MeshInstance3D:
		hewing = [part,Hewer.new(part.mesh,[1.,1.9,1.35][world.look.fill])]
		hewing[1].task = WorkerThreadPool.add_task(hewing[1].work,false,"stones")
const Hewer := preload("res://world/look/hewer.gd")
var rough := []
var hewing = null	# the part, and the worker on it
var hewn := {}	# the part and its own mesh, by id
var splinter: ArrayMesh
var furthest := 0.	# how far a corner was moved
var odd := 0	# faces that belong to no whole stone


func rock() -> ShaderMaterial:
	if not skins.has("rock"):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://world/look/rock.gdshader")
		mat.set_shader_parameter("stone",maps.plaster_a)
		mat.set_shader_parameter("stone_n",maps.plaster_n)
		mat.set_shader_parameter("grime",preload("res://world/look/maps/grime.png"))
		skins["rock"] = mat
	return skins["rock"]


# What went with a mile of road is struck off the lists, a few dozen lines at a time.
func forget() -> void:
	for id: int in miles.keys():
		if not is_instance_valid(miles[id]):
			miles.erase(id)
			stale = [[crowns,crowns.keys()]]
			for list: Dictionary in [tended,ribbons,hewn,adopted]:
				stale.append([list,list.keys()])
	var left := 60
	while left>0 and not stale.is_empty():
		left -= 1
		var list: Dictionary = stale[0][0]
		if stale[0][1].is_empty():
			stale.pop_front()
			continue
		var key = stale[0][1].pop_back()
		if not list.has(key):
			continue
		if is_same(list,crowns):
			left -= 8
			crowns[key] = crowns[key].filter(func(row: Array) -> bool: return is_instance_valid(row[0]))
			if crowns[key].is_empty():
				crowns.erase(key)
		elif not is_instance_valid(list[key] if is_same(list,adopted) else list[key][0]):
			list.erase(key)
var stale := []


func thin() -> void:
	super()
	for list: Dictionary in [beds,groves]:
		for key in list:
			if is_instance_valid(list[key]):
				list[key].queue_free()
		list.clear()
	for id: int in tended:
		var part = tended[id][0]
		if is_instance_valid(part) and part.name=="OakSavanna":
			part.material_override.set_shader_parameter("crowns_from",LEAFY[world.look.fill])
	if skins.has("brush"):
		skins["brush"].set_shader_parameter("reach",LEAFY[world.look.fill])


func untend() -> void:
	leave()
	if is_instance_valid(verges):
		verges.queue_free()
	for id: int in tended:
		if not is_instance_valid(tended[id][0]):
			continue
		var part: GeometryInstance3D = tended[id][0]
		var wore = tended[id][1]
		if part.name=="OakSavanna":
			part.material_override.set_shader_parameter("crowns_from",0.)
		elif part.name.begins_with("Prairie_"):
			part.visible = true
		elif wore is Array and part is Label3D:
			part.shaded = wore[0]
			part.modulate = wore[1]
		elif wore is Array:
			part.material_override = wore[0]
			for i in wore[1].size():
				part.set_surface_override_material(i,wore[1][i])
		else:
			part.material_override = wore
	tended.clear()
	for id: int in built:
		if is_instance_valid(built[id]):
			built[id].take_down()
	built.clear()
	for id: int in hewn:
		if is_instance_valid(hewn[id][0]):
			if hewn[id][0] is MultiMeshInstance3D:
				hewn[id][0].multimesh.mesh = hewn[id][1]
			else:
				hewn[id][0].mesh = hewn[id][1]
	hewn.clear()
	rough.clear()
	for id: int in ribbons:
		if is_instance_valid(ribbons[id][0]):
			ribbons[id][0].material_override = ribbons[id][1]
	ribbons.clear()
	miles.clear()
	ahead.clear()
	crowns.clear()
	for list: Dictionary in [beds,groves]:
		for key in list:
			if is_instance_valid(list[key]):
				list[key].queue_free()
		list.clear()
	if is_instance_valid(laid):
		laid.set_shader_param("land",0.)
		if not world.look.places.values().any(func(place): return place.soil==laid):
			laid.set_shader_param("gate_area",NOWHERE)
	laid = null
	painted = false


func picture(from: Environment) -> Environment:
	var e := super(from)
	# The land runs out a few miles off. Past that the air is as pale as the haze over it.
	air.set_shader_parameter("below",1.45)
	return e


func tar(from: ShaderMaterial) -> ShaderMaterial:
	var mat := super(from)
	mat.set_shader_parameter("straw",tint)
	return mat


# The place's own ribbons go back when its sky does. These stay until the whole look goes.
func leave() -> void:
	var kept := ribbons
	ribbons = {}
	super()
	ribbons = kept


# ---- grass round the player, square by square, never on tar or in a place's own ground

func grow(at: Vector3) -> void:
	var reach: int = maxi(1,(0 if phone else 1)+world.look.fill)
	var here := Vector2i(floori(at.x/CELL),floori(at.z/CELL))
	if stepped%20==0:
		for key: Vector2i in beds.keys():
			if maxi(absi(key.x-here.x),absi(key.y-here.y))>reach+1:
				if is_instance_valid(beds[key]):
					beds[key].queue_free()
				beds.erase(key)
	# One square is sown at a time, on a worker.
	if sowing_bed!=null:
		if not WorkerThreadPool.is_task_completed(sowing_bed.task):
			return
		WorkerThreadPool.wait_for_task_completion(sowing_bed.task)
		beds[sowing_bed.key] = bed(sowing_bed)
		sowing_bed = null
		return
	var best := Vector2i.MAX
	var least := INF
	for x in range(-reach,reach+1):
		for z in range(-reach,reach+1):
			var key := here+Vector2i(x,z)
			if not beds.has(key) and x*x+z*z<least:
				least = x*x+z*z
				best = key
	if best!=Vector2i.MAX:
		sowing_bed = survey(best)
		if sowing_bed==null:
			beds[best] = null
		else:
			sowing_bed.task = WorkerThreadPool.add_task(sowing_bed.sow)
var sowing_bed: Plot


func _exit_tree() -> void:
	if hewing!=null:
		WorkerThreadPool.wait_for_task_completion(hewing[1].task)
	if sowing_bed!=null:
		WorkerThreadPool.wait_for_task_completion(sowing_bed.task)


# In the cities the streets are drawn on the ground, and grass would stand in them.
func in_town(at: Vector2) -> bool:
	return Plan.AREAS.values().any(func(area: Rect2) -> bool: return area.grow(-60.).has_point(at))


# All a worker needs to sow one square: the ground's own corners and the road's own points, read here.
func survey(key: Vector2i) -> Plot:
	var site = world.scenery
	var origin := Vector3(key.x*CELL,0,key.y*CELL)
	var corner: Vector3 = origin-world.position
	var centre := corner+Vector3(CELL*.5,0,CELL*.5)
	if site==null or site.reserved(centre,CELL*.75) or Vector2(origin.x,origin.z).length()<175. or in_town(Vector2(origin.x,origin.z)):
		return null
	if world.game.town and world.game.town.covers(Vector3(centre.x,0,centre.z)+world.position,CELL*.75):
		return null
	var plot := Plot.new()
	plot.key = key
	plot.corner = Vector2(corner.x,corner.z)
	plot.place = Vector2(origin.x,origin.z)
	plot.tries = roundi((300 if phone else 620)*[.45,.75,1.][world.look.fill])
	plot.step = world.relief.STEP
	var across := ceili(CELL/plot.step)+2
	plot.across = across
	plot.from = Vector2i(floori(corner.x/plot.step),floori(corner.z/plot.step))
	for z in across:
		for x in across:
			plot.heights.append(world.relief.node_height((plot.from.x+x)*int(plot.step),(plot.from.y+z)*int(plot.step),world.relief.route_nodes))
	for lane in world.roads:
		var wide: float = lane.half+1.4
		if not lane.nearby(Vector3(centre.x,0,centre.z),CELL*.75+4.):
			continue
		for x in range(floori((corner.x-wide)/lane.BIN),floori((corner.x+CELL+wide)/lane.BIN)+1):
			for z in range(floori((corner.z-wide)/lane.BIN),floori((corner.z+CELL+wide)/lane.BIN)+1):
				for sample: Vector2 in lane.bins.get(Vector2i(x,z),[]):
					plot.tar.append(Vector3(sample.x,sample.y,wide+1.1))
	return plot


class Plot:
	var task := -1
	var key: Vector2i
	var corner: Vector2	# in the atlas, where roads and ground are kept
	var place: Vector2	# in the world
	var tries := 0
	var step := 8.
	var across := 0
	var from: Vector2i
	var heights := PackedFloat32Array()
	var tar := PackedVector3Array()
	var rows := PackedFloat32Array()

	# The lower and the higher of the two ways the ground's mesh may be split at this spot.
	func sill(p: Vector2) -> Vector2:
		var g := p/step-Vector2(from)
		var x := clampi(floori(g.x),0,across-2)
		var z := clampi(floori(g.y),0,across-2)
		var u := g.x-x
		var v := g.y-z
		var nw := heights[z*across+x]
		var ne := heights[z*across+x+1]
		var sw := heights[(z+1)*across+x]
		var se := heights[(z+1)*across+x+1]
		var plane := nw+(ne-nw)*u+(sw-nw)*v
		var saddle := nw+se-ne-sw
		var first := plane+saddle*maxf(0.,u+v-1.)
		var second := plane+saddle*minf(u,v)
		return Vector2(minf(first,second),maxf(first,second))

	func sow() -> void:
		var dice := RandomNumberGenerator.new()
		dice.seed = hash(key)
		var stands := FastNoiseLite.new()
		stands.seed = 9
		stands.frequency = .045
		for i in tries:
			var off := Vector2(dice.randf(),dice.randf())*CELL
			var patch := smoothstep(-.18,.42,stands.get_noise_2dv(place+off))
			if dice.randf()>.05+.95*patch:
				continue
			var p := corner+off
			var paved := false
			for s in tar:
				if (p.x-s.x)*(p.x-s.x)+(p.y-s.y)*(p.y-s.y)<s.z*s.z:
					paved = true
					break
			if paved:
				continue
			var low := sill(p)
			if low.y-low.x>1.1:
				continue
			var tall := lerpf(.14,.86,pow(dice.randf(),2.4))*(.45+.55*patch)
			for card in 2:
				var b := Basis(Vector3.UP,dice.randf()*PI).scaled_local(Vector3(tall*dice.randf_range(1.2,1.9),tall*dice.randf_range(.8,1.1),1))
				rows.append_array([b.x.x,b.y.x,b.z.x,off.x+dice.randfn()*.08,b.x.y,b.y.y,b.z.y,low.x+tall*.43,b.x.z,b.y.z,b.z.z,off.y+dice.randfn()*.08])


func bed(plot: Plot) -> MultiMeshInstance3D:
	if plot.rows.is_empty():
		return null
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = card_mesh()
	batch.instance_count = plot.rows.size()/12
	batch.buffer = plot.rows
	var node := MultiMeshInstance3D.new()
	node.name = "Grass"
	node.multimesh = batch
	node.material_override = skin("sprig")
	node.visibility_range_end = 46. if phone else 74.
	node.visibility_range_end_margin = 6.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.global_position = Vector3(plot.place.x,0,plot.place.y)
	return node


func card_mesh() -> QuadMesh:
	if blade==null:
		blade = QuadMesh.new()
	return blade
var blade: QuadMesh


# ---- leaves in place of the nearest crowns

func leaf(at: Vector3) -> void:
	if world.look.fill==0:
		return
	var here := Vector2i(floori(at.x/LEAF_CELL),floori(at.z/LEAF_CELL))
	if stepped%20==10:
		for key: Vector2i in groves.keys():
			if maxi(absi(key.x-here.x),absi(key.y-here.y))>3 or not crowns.has(key):
				if is_instance_valid(groves[key]):
					groves[key].queue_free()
				groves.erase(key)
	for x in range(-2,3):
		for z in range(-2,3):
			var key := here+Vector2i(x,z)
			if crowns.has(key) and not groves.has(key):
				groves[key] = grove(key)
				return


func grove(key: Vector2i) -> MultiMeshInstance3D:
	var origin := Vector3(key.x*LEAF_CELL,0,key.y*LEAF_CELL)
	var rows: Array = crowns[key]
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(key)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = leaf_ball()
	batch.instance_count = rows.size()
	for i in rows.size():
		var r: float = rows[i][2]
		var h: float = rows[i][3]
		var turned := Basis(Vector3.UP,dice.randf()*TAU).scaled_local(Vector3(r*dice.randf_range(.86,1.1),h*.56,r*dice.randf_range(.86,1.1)))
		batch.set_instance_transform(i,Transform3D(turned,rows[i][1]+Vector3(0,h*.50,0)-origin))
	var node := MultiMeshInstance3D.new()
	node.name = "Leaves"
	node.multimesh = batch
	if not skins.has("brush"):
		skins["brush"] = skin("leaves").duplicate()
		skins["brush"].set_shader_parameter("reach",LEAFY[world.look.fill])
	node.material_override = skins["brush"]
	node.visibility_range_end = LEAFY[world.look.fill]+LEAF_CELL
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if phone else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(node)
	node.global_position = origin
	return node
