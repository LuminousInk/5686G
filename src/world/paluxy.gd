extends RefCounted

# Call bind_site once after the corridor's normal sector listeners. These are
# ordinary resolver entries, so replacements and deltas retain individual IDs.
const Kit = preload("res://world/paluxy_kit.gd")
const SOURCES := {
	"landmark.paluxy_span":"8B2B6E8DB5","prop.paluxy_bent":"DBD3C6BE12",
	"landmark.paluxy_incline":"712B022A68","landmark.paluxy_shelf":"B5A30AE2E0",
	"landmark.paluxy_headframe":"3DFCD31B32","landmark.paluxy_adit":"5AE0F45295",
	"landmark.paluxy_shed":"E371205CAD","prop.paluxy_barricade":"5F5625DB66",
	"prop.paluxy_scrap":"A716907476"}
const RIM := 19.5
const CROSSING := -26.0


static func bind_site(world) -> void:
	var stream = world.sectors
	var plan := []
	var resolver = world.resolver
	var origin: Vector3 = stream.location("paluxy",[0,0,0])
	for i in 16:
		add(plan,resolver,"landmark.paluxy_span",str(i),Vector3(-23.75+i*2.5,RIM,CROSSING),
			Vector3(2.5,.24,2.8),i)
	for side in [-1,1]:
		var x: float = -5+21.5*side
		add(plan,resolver,"prop.paluxy_bent",str(side),Vector3(-5+19*side,RIM,CROSSING),
			Vector3(.5,5,3.7),side)
		var end: Vector3 = stream.location("paluxy",[x,0,22])-origin
		add(plan,resolver,"landmark.paluxy_incline",str(side),Vector3(x,RIM,-15),
			Vector3(2.9,.32,37),end.y-RIM-.25)
	add(plan,resolver,"landmark.paluxy_shelf","camp",Vector3(-61,RIM,-28),Vector3(35,24,35))
	add(plan,resolver,"landmark.paluxy_adit","7",Vector3(-68,RIM,-26),Vector3(17,16,27))
	add(plan,resolver,"landmark.paluxy_headframe","east",Vector3(-42,RIM,-18.6),Vector3(5,13,5))
	for side in [-1,1]:
		add(plan,resolver,"landmark.paluxy_shed",str(side),Vector3(-56+side*3,RIM,-27+side*11),
			Vector3(12,5,7),side)
		add(plan,resolver,"prop.paluxy_barricade",str(side),Vector3(-46,RIM,-27+side*14),
			Vector3(14,2.3,.25))
	for i in 4:
		add(plan,resolver,"prop.paluxy_scrap",str(i),Vector3(-32-i*10,RIM,-26+(-4 if i%2 else 4.6)),
			Vector3(3,1.7,2),i)
	stream.sector_started.connect(layout.bind(plan))
	stream.instantiated.connect(detail)


static func add(plan: Array, resolver, key: String, slot: String, pos: Vector3, size: Vector3, arg := 0.) -> void:
	var item: Dictionary = resolver.spec(key,size,Color("9a4b31"),key.get_slice("_",1).capitalize())
	item.id += "_"+slot
	item.instance_id = item.id
	item.ls_tag = "LS-"+SOURCES[key]
	item.collision = "none" # Kit installs fitted colliders independently of the visual.
	item.local_position = [pos.x,pos.y,pos.z]
	item.fallback_greybox.section = key.trim_prefix("landmark.").trim_prefix("prop.").trim_prefix("paluxy_")
	item.fallback_greybox.argument = arg
	plan.append(item)


static func layout(id: String, entries: Array, plan: Array) -> void:
	if id!="paluxy":
		return
	# The existing tagged chalk ledges become continuous offset shelves. The
	# central road and apex spawn are clear, with a climb up each inside wall.
	for item in entries:
		if item.asset_tag!="landmark.chalk_ledge":
			continue
		var point: Array = item.transform.pos
		var side := signf(point[0])
		var row := roundi((point[2]+70.)/22.)
		var height: float = [22.,29.,RIM,16.,13.,20.,17.][row]
		var distance: float = [34,35,29.5,39,40,35,34][row]
		item.local_position = [-5+distance*side,height,point[2]]
		item.collision = "none"
		item.fallback_greybox.section = "shelf"
		item.fallback_greybox.size = [19 if row==2 else 24,height+4,22.1]
		item.fallback_greybox.argument = side*(row+1)
	entries.append_array(plan)


static func detail(id: String, part: Node3D) -> void:
	if id!="paluxy":
		return
	var data: Dictionary = part.get_meta("fallback_greybox")
	if data.has("section"):
		Kit.new().build(part,data)
