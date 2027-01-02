extends "res://world/look/works.gd"
# The yard of the Wattz Mega-Fab. Places are metres from the sector's origin; the fab's front is the line z -36, the bays stand out from it to z -27.
# The way in is x 123 to 131, from the gatehouse up to the bays. The company town's lots and its ridge path (taylor/plat.gd) stay clear.
const SET := {
	"booth":[[134.6,14.,180.,0.,1.]],
	"arm":[[131.9,12.4,0.,0.,1.]],
	"lamp_post":[[104.4,-19.,60.,0.,1.],[120.,-19.,-90.,0.,1.],[134.4,-19.,-90.,0.,1.],[99.,9.,90.,0.,1.],[121.6,8.,90.,0.,1.],[137.4,8.6,180.,0.,1.]],
	"planter":[[161.4,-15.4,0.,0.,1.],[172.6,-15.4,40.,0.,1.],[121.4,13.,90.,0.,1.],[98.2,3.4,20.,0.,.9]],
	"charger":[[104.5,-27.4,0.,0.,1.],[119.5,-27.4,0.,0.,1.],[134.5,-27.4,0.,0.,1.]],
	"cartons_a":[[93.6,-24.6,0.,0.,1.],[109.2,-24.8,90.,0.,1.],[137.6,-24.6,0.,0.,1.],[146.4,-24.8,180.,0.,1.]],
	"cartons_b":[[95.2,-24.5,90.,0.,1.],[115.6,-24.6,0.,0.,1.],[139.2,-24.4,180.,0.,1.],[146.5,-22.8,90.,0.,1.]],
	"heap_a":[[149.,-8.6,0.,-.1,1.]],
	"heap_b":[[154.,-2.6,70.,-.1,1.],[146.4,1.2,160.,-.1,.9]],
	"wirepanel":[[143.,-14.,180.,0.,1.],[147.,-14.,180.,0.,1.],[151.,-14.,180.,0.,1.],[155.,-14.,180.,0.,1.],[157.,-12.,90.,0.,1.],[157.,-8.,90.,0.,1.],[157.,-4.,90.,0.,1.],[157.,0.,90.,0.,1.],[157.,4.,90.,0.,1.],
		[143.,6.,0.,0.,1.],[147.,6.,0.,0.,1.],[151.,6.,0.,0.,1.],[155.,6.,0.,0.,1.],[141.,-12.,-90.,0.,1.],[141.,-8.,-90.,0.,1.],[141.,4.,-90.,0.,1.]],
	"horn":[[121.9,-11.,0.,0.,1.],[158.6,-16.,0.,0.,1.]],
	"notice_a":[[120.6,17.,0.,0.,1.]],
	"notice_b":[[140.5,-5.2,-90.,0.,1.]],
	"notice_c":[[133.9,-16.,0.,0.,1.]]}
const SOLID := {
	"booth":[Vector3(2.9,2.4,2.9),Vector3(0,1.2,0)],"arm":[Vector3(.5,1.1,.5),Vector3(0,.5,0)],"lamp_post":[Vector3(.4,3.,.4),Vector3(0,1.5,0)],"planter":[Vector3(1.4,.8,1.4),Vector3(0,.4,0)],
	"charger":[Vector3(1.1,2.1,.6),Vector3(0,1.05,-.25)],"cartons_a":[Vector3(1.25,1.6,1.2),Vector3(0,.8,0)],"cartons_b":[Vector3(1.25,1.1,1.2),Vector3(0,.55,0)],
	"heap_a":[Vector3(4.,1.4,4.),Vector3(0,.7,0)],"heap_b":[Vector3(3.2,1.2,3.2),Vector3(0,.6,0)],"wirepanel":[Vector3(4.,2.4,.12),Vector3(0,1.2,0)],"horn":[Vector3(.35,3.,.35),Vector3(0,1.5,0)],
	"notice_a":[Vector3(1.9,2.1,.15),Vector3(0,1.05,0)],"notice_b":[Vector3(1.9,2.1,.15),Vector3(0,1.05,0)],"notice_c":[Vector3(1.9,2.1,.15),Vector3(0,1.05,0)]}
const TUBE := Color(.25,1.,.88)


func _init() -> void:
	origin = Vector3(561,0,1914)
	level = Vector2(112,-4)
	pieces = SET
	solid = SOLID
	rust = .8
	ruddy = .5
	streaks = .12
	upkeep = 3.
	# Taken, tagged and waiting for a price.
	wrecks = [["hauler",153.2,-10.4,84.,0.,Vector3.ZERO,false]]
	tall = ["booth","lamp_post","horn","wirepanel","planter"]
	shady = ["plant","tower","bay_a","bay_b","bay_c","bay_d","billboard","booth","wirepanel","planter","boss","clerk_a","clerk_b","meter","shopper"]
	crisp = ["notice_a","notice_b","notice_c","booth"]
	leans = ["wreck","cartons_a","cartons_b","heap_a","heap_b"]


func build(relief: Callable, maps: Dictionary, packed: PackedScene, also: PackedScene = null) -> void:
	super(relief,maps,packed,also)
	stripes(relief)


# Yard markings, laid over the slope a pace at a time: a slot for each dock door, the edge of the way in, and a place to queue.
func stripes(relief: Callable) -> void:
	var rows := []
	for x: float in [91.2,97.,102.8,106.2,112.,117.8,136.2,142.,147.8]:
		rows.append([Vector2(x,-25.6),Vector2(x,-14.8),"d9a42a"])
	for x: float in [123.2,130.8]:
		rows.append([Vector2(x,-26.),Vector2(x,18.),"cfd3cb"])
	for z: float in [3.4,4.6,5.8,7.]:
		rows.append([Vector2(104.,z),Vector2(116.,z),"2f8f88"])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for row: Array in rows:
		var along: Vector2 = row[1]-row[0]
		var side := along.orthogonal().normalized()*.07
		var steps := ceili(along.length()/.8)
		var tone := Color(row[2])
		tone.a = 2./15.
		for i in steps+1:
			var c: Vector2 = row[0]+along*i/steps
			for s: float in [-1.,1.]:
				var p := c+side*s
				st.set_color(tone)
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(along.length()*i/steps,s*.07))
				st.add_vertex(Vector3(p.x,relief.call(origin.x+p.x,origin.z+p.y)+.022,p.y))
			if i<steps:
				for k: int in [0,1,2,1,3,2]:
					st.add_index(n+i*2+k)
		n += steps*2+2
	var node := MeshInstance3D.new()
	node.name = "Stripes"
	node.mesh = st.commit()
	node.material_override = scrap
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 110. if phone else 180.
	add_child(node)


func here(slot: Node3D, at: Vector3) -> Vector3:
	return global_transform.affine_inverse()*(slot.global_transform.orthonormalized()*at)


# White steam off the chimneys.
func breathe(slot: Node3D) -> void:
	for spot: Vector3 in [Vector3(-31.,27.6,-6.),Vector3(-21.5,27.6,-6.),Vector3(26.,25.6,-6.)]:
		var node := card(here(slot,spot),Vector2(11.,30.),preload("res://world/look/smoke.gdshader"))
		node.name = "Steam"
		node.material_override.set_shader_parameter("thick",.55)
		node.material_override.set_shader_parameter("dark",Color(.60,.62,.62))
		node.material_override.set_shader_parameter("lit",Color(.97,.97,.95))


func shine(slot: Node3D) -> void:
	glow(here(slot,Vector3(-2.3,3.4,2.6)),9.,1.6,TUBE)


# Nothing here burns, so nothing flickers like a fire.
func _process(_delta: float) -> void:
	pass
