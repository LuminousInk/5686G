extends "res://world/look/place_look.gd"
# Waco Bridge, as the Texas Brotherhood holds it: poured walls, plate and discipline at the south end of an old river truss, under the clean cold sky behind a front.
# The bridge itself is put up with the road, not with the place, so it is dressed mile by mile as the road comes in.
const BRIDGE := Vector2(-56,-1943)
var seen_miles := {}


func _init() -> void:
	sector = "waco_bridge"
	middle = Vector2(-56,-1868)
	sky_map = "sky_front"
	sun_at = Vector3(-.68,.40,.62)
	cast = Vector3.ONE
	sun = Vector3(.84,.74,.60)
	exposure = 1.7
	saturation = .96
	haze = [Color(.55,.60,.66),.0017]
	plated = true
	bare = true
	soot = .5
	lush = 1.7
	burn = Vector3(.88,.86,.84)
	if phone:
		haze = [Color(.60,.63,.66),.0008]
		phone_sun = [Color(1.,.93,.84),.76]
		phone_power = 1.75
	way = ["asphalt",-30.,0.]	# the highway brings its own surface
	spread = Vector2(330,420)
	lane = Vector2(0,4)
	road = true
	sow = Rect2(-46,-24,92,72)
	wanted.append_array(["plaster_a","plaster_n","daub"])
	works_kit = "res://world/look/maps/span.glb"
	also_kit = "res://world/look/maps/fort.glb"


func shelter() -> Array:
	return [Vector2(-13,-4),Vector2(13,-4),Vector2(-13,6),Vector2(13,6),Vector2(-17,12),Vector2(19,12),Vector2(-9,24),Vector2(9,22)]


func hold() -> Node3D:
	var works := preload("res://world/look/bridge_guard.gd").new()
	works.build(relief,maps,kit,also)
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	var walls := 0
	for slot: Node in mounted.get_children():
		match slot.get_meta("asset_tag",""):
			"landmark.brazos_bridge":
				works.stand_for("house_w" if slot.position.x<0. else "house_e",kit,slot,190.)
			"prop.jersey_barrier":
				walls += 1
				works.stand_for("twall_a" if walls%2 else "twall_b",kit,slot,120.)
			"landmark.toll_gate":
				works.stand_for("gate",kit,slot,190.)
			"npc.bos_paladin":
				works.stand_for("paladin",kit,slot,90.,0.,180.)
	return works


func update(at: Vector3, nearest := true) -> void:
	super(at,nearest)
	if held==null or not is_instance_valid(held) or Engine.get_physics_frames()%8!=0 and not world.sectors.budget.travel:
		return
	for mile: Node3D in world.chunks.values():
		if not seen_miles.has(mile.get_instance_id()):
			seen_miles[mile.get_instance_id()] = true
			span(mile)


# Every bar of the crossing is a plain block. Near to, the riveted work stands in its place; far off the blocks still do.
func span(mile: Node3D) -> void:
	for bar: Node in mile.find_children("*","StaticBody3D",true,false):
		var tag: String = bar.get_meta("asset_tag","")
		if not tag.begins_with("prop.roadside_") or not bar.get_meta("placeholder_pending",true):
			continue
		for block: MeshInstance3D in bar.find_children("*","MeshInstance3D",true,false):
			weather(block)
		var from := Vector2(bar.global_position.x,bar.global_position.z)-BRIDGE
		if absf(from.x)>9. or absf(from.y)>75.:
			continue
		match tag:
			"prop.roadside_833c23":
				var nth := roundi(from.y/20.)
				var id := "bay_c" if nth==-3 else ("bay_b" if nth==1 and from.x>0. or nth==-2 and from.x<0. else "bay_a")
				beside(bar,id,Vector3(0,5,0))
			"prop.roadside_88462d","prop.roadside_984a2d":
				hide_near(bar)
			"prop.roadside_6c3828":
				beside(bar,"strut",Vector3(0,.10,0))
			"prop.roadside_c9bba4":
				for i in 14:
					beside(bar,["rail_a","rail_b","rail_c"][(i*2+int(from.x>0.))%3],Vector3(0,.01,-65.+i*10.),110.)
			"prop.roadside_69635b":
				for z in [-50.,-18.,18.,50.]:
					beside(bar,"pier",Vector3(0,.02,z),260.,false)


func beside(bar: Node3D, id: String, at: Vector3, near := 170., instead := true) -> void:
	if not held.meshes.has(id):
		held.learn(kit)
	var node := MeshInstance3D.new()
	node.name = "Span"
	node.mesh = held.meshes[id]
	node.material_override = held.scrap
	node.position = at
	node.lod_bias = .35 if phone else .9
	node.visibility_range_end = near
	if phone and not id.begins_with("bay"):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.add_child(node,true)
	if instead:
		hide_near(bar,near)


func hide_near(bar: Node3D, near := 170.) -> void:
	for block: GeometryInstance3D in bar.get_node("VisualRoot").find_children("*","GeometryInstance3D",true,false):
		block.visibility_range_begin = near
		block.visibility_range_begin_margin = 0.


func paint_on(tone: String, size: Vector3) -> int:
	# The stops beside the road are put together from sheet iron.
	return 1 if tone in ["262f32","9c4f32","e64126","f4dfaf","fbb047","378085"] else super(tone,size)
