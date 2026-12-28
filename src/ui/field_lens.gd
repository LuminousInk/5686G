extends RefCounted

# One nominated example of each download. The point is a streaming anchor,
# in sector metres or (for the three roadside groups) in world metres.
# The last three values are azimuth, elevation and distance in subject lengths.
# Short captions are consistent across ZIPs and packs. Search and tooltips
# can also use the creator's title from the installed collection.
const Stock = preload("res://world/model_stock.gd")
const NAMES := {
	"yard":"Brazos Boneyard",
	"fort_hood":"Fort Hood",
	"capitol":"New Austin",
	"wattz":"Wattz",
	"mart":"Round Rock",
	"nukees":"Nuk-ee’s",
	"mission":"San Antone Mission",
	"stockyards":"Fort Worth Stockyards",
	"eden":"Eden",
	"carswell":"Carswell",
	"cota":"Circuit of the Americas",
	"gruene":"Gruene Hall",
	"dealey":"Dealey Plaza",
	"sunset":"Sunset Service",
	"landing":"Guadalupe landing",
	"paluxy":"Paluxy Canyon"}
const LABELS := [
	".308 machine gun", "9 mm submachine gun", "AEP 9",
	"Caseless minigun", "DKS-501", "10 mm pistol",
	"10 mm SMG", "Shotgun", "Gauss rifle",
	"Laser musket", "Laser rifle", "Laser rifle, earlier model",
	"Nuke grenade", "Pipe rifle", "Plasma caster",
	"Shishkebab", "S.M.M.G.", "That Gun",
	"Workshop laser pistol", "Stealth suit", "Fallout girl",
	"Heavy combat armor", "Desert ranger", "T-45d power armor",
	"T-51 power armor", "Vault Girl", "Vault Girl figurine",
	"Deathclaw", "Robot gunslinger", "Shepherd",
	"Sentry bot", "Assaultron", "Giant cockroach",
	"Randy · Mister Handy", "Nursetron", "Protectron",
	"D.A.V.E. · Robobrain", "Securitron", "Battle bus",
	"Corvega", "Vertibird", "Salvaged sedan",
	"Corvega salvage", "Downed Vertibird", "Highwayman",
	"Motorcycle", "Weathered coupe", "Custom motorcycle",
	"Highway billboards", "Chemistry lab", "Fuel pump",
	"Shop furnishings", "Medical station", "Port-A-Diner",
	"Shed and salvage", "High-rise", "Armor service rig",
	"Windmill", "Station bench", "Vault door",
	"Window fittings", "12.7 mm ammunition box", "Ampersand",
	"Battery", "Chainsaw", "Tactical pack",
	"Terminal", "Wrist computer", "Rations",
	"Creation kit", "Grape Mentats", "Steel crate",
	"Nuka-Cola bottle", "Nuka-Cola", "Plaid skirt",
	"Psycho", "Stimpak", "Turret variants",
	"Turret", "Fern", "Ditch Dog"]
const ROWS := [
	["fort_hood",28.7,16.5,0,8,1.01], # 00
	["nukees",59,-61,-14,8,1.01], # 01
	["wattz",99,-25,6,8,1.8], # 02
	["fort_hood",28.7,16.5,0,8,1.01], # 03
	["fort_hood",28.7,16.5,0,8,1.01], # 04
	["capitol",-36,-47,9,8,1.8], # 05
	["nukees",59,-61,-14,8,1.01], # 06
	["fort_hood",28.7,16.5,0,8,1.01], # 07
	["wattz",99,-25,6,8,1.01], # 08
	["stockyards",-33,-28.6,14,8,1.01], # 09
	["wattz",99,-25,6,8,1.01], # 10
	["capitol",-36,-47,9,8,1.01], # 11
	["stockyards",-33,-28.6,16,23,5.1], # 12
	["nukees",59,-61,-14,8,1.01], # 13
	["wattz",99,-25,6,8,1.01], # 14
	["nukees",59,-61,-14,8,1.01], # 15
	["fort_hood",28.7,16.5,0,8,1.01], # 16
	["capitol",-36,-47,9,8,1.8], # 17
	["wattz",99,-25,6,8,1.8], # 18
	["fort_hood",40.3,15.4,-18,11,1.36], # 19
	["mart",30,6,-16,12,1.41], # 20
	["dealey",44,19,27,4,1.51], # 21
	["yard",-12,-13,10,9,1.51], # 22
	["fort_hood",48,18,-15,6,1.32], # 23
	["fort_hood",66,17,11,5,1.84], # 24
	["eden",23.5,-44.8,-22,9,1.44], # 25
	["mart",30,6,-20,13,1.47], # 26
	["carswell",-48,-30,12,6,1.5], # 27
	["stockyards",-45.1,18.6,176,9,1.41], # 28
	["capitol",-26.5,-46,-32,16,1.8], # 29
	["fort_hood",57,21.8,-29,11,1.48], # 30
	["wattz",112,-25.8,-17,11,1.46], # 31
	["mart",28.6,9.8,10,43,1.6], # 32
	["yard",-8,-17,20,19,1.86], # 33
	["mission",47.3,-19.6,18,6,1.45], # 34
	["wattz",107,1,-9,6,1.67], # 35
	["wattz",108,-9,-12,17,1.6], # 36
	["wattz",101,1,19,13,1.44], # 37
	["nukees",25,-16,61,14,0.94], # 38
	["wattz",117,-21,52,14,0.95], # 39
	["fort_hood",74,-9,-28,42,1.145], # 40
	["capitol",-19,-34.6,-26,13,1.05], # 41
	["cota",84,-59,27,33,0.98], # 42
	["paluxy",-11,10,33,10,1.05], # 43
	["capitol",-14,-27,61,17,1.08], # 44
	["nukees",33,-32,59,12,0.97], # 45
	["sunset",-297,1593.1,16,15,1.07], # 46
	["nukees",30,-30,29,13,1.06], # 47
	["sunset",-274,1606.3,-63,9,1.17], # 48
	["mission",57,-21,-29,17,0.99], # 49
	["sunset",-307,1598.4,-16,10,1.56], # 50
	["mart",39.5,-5.1,9,10,0.91], # 51
	["mission",49,-22,30,13,1.48], # 52
	["sunset",-292.3,1585.8,18,11,1.18], # 53
	["sunset",-293,1566,-34,16,1.21], # 54
	["dealey",227,-41,-36,10,1.58], # 55
	["fort_hood",66,17,-38,8,1.51], # 56
	["sunset",-289.3,1616.3,-29,1,1.34], # 57
	["sunset",-297.62,1585.8,18,17,1.32], # 58
	["eden",15,-50,-17,6,1.44], # 59
	["mart",39.5,-5.1,-83,3,.704], # 60
	["fort_hood",24.65,16.53,-34,26,1.15], # 61
	["wattz",105.6,-24,-18,20,1.17], # 62
	["wattz",105.6,-24,-12,18,1.44], # 63
	["landing",-203,5856.8,35,28,1.18], # 64
	["fort_hood",24.65,16.53,36,14,1.36], # 65
	["wattz",105.6,-24,-15,11,1.61], # 66
	["fort_hood",24.65,16.53,21,22,1.39], # 67
	["gruene",-51.69,-11.12,14,21,1.04], # 68
	["eden",23.5,-44.8,-18,15,1.19], # 69
	["mission",61.2,-20,18,16,1.37], # 70
	["paluxy",-10,24,15,25,1.06], # 71
	["stockyards",-55,11,31,13,4.3], # 72
	["stockyards",-55,11,-9,17,4.33], # 73
	["mart",30,6,-16,15,1.4], # 74
	["mission",61.2,-20,14,13,1.44], # 75
	["mission",61.2,-20,27,22,1.38], # 76
	["fort_hood",56.5,-6,44,13,1.64], # 77
	["capitol",-45.5,-42,11,14,1.54], # 78
	["eden",12,-41,34,17,1.15], # 79
	["yard",-8.71,-12.35,19,12,3.73]] # 80
var selected := -1
var anchor := Vector3.ZERO
var found := false


static func place(slot: int) -> String:
	return NAMES[ROWS[slot][0]]


static func title(slot: int) -> String:
	return LABELS[slot]


static func source_name(slot: int) -> String:
	return str(Stock.records[slot].name).strip_edges()


static func caption(slot: int) -> String:
	var words := title(slot)
	if words.length()>29:
		words = words.left(28).strip_edges()+"…"
	return "%02d   %s"%[slot+1,words]


func move(guide,direction: int) -> void:
	var index := selected
	for i in ROWS.size():
		index = posmod(index+direction,ROWS.size())
		if Stock.available(index):
			visit(guide,index)
			return


func visit(guide,slot: int) -> void:
	guide.enter()
	guide.dragging = false
	begin(guide,slot)
	guide.host.cover()


func begin(guide,slot: int) -> void:
	selected = slot
	found = false
	var row: Array = ROWS[slot]
	var world = guide.world
	anchor = Vector3(row[1],0.,row[2])
	if row[0] in ["yard","sunset","landing"]:
		anchor.y = guide.floor_at(anchor)
	else:
		anchor = world.sectors.location(row[0],[row[1],0.,row[2]])
	guide.destination = caption(slot)
	guide.camera.position = anchor+Vector3(2.,4.,5.)
	guide.camera.fov = 48.
	guide.camera.look_at(anchor)


func nearest(tree: SceneTree) -> Node3D:
	var best: Node3D
	var range_sq := 55.*55.
	for item: Node3D in tree.get_nodes_in_group(&"field_model"):
		if item.get_meta("model_slot",-1)!=selected or item.is_queued_for_deletion():
			continue
		if selected==54 and item.get_meta("model_piece","")!="":
			continue
		var dist := anchor.distance_squared_to(item.global_position)
		if dist<range_sq:
			best = item
			range_sq = dist
	return best


func frame(guide) -> bool:
	var camera: Camera3D = guide.camera
	var item := nearest(camera.get_tree())
	found = item!=null
	if not item:
		guide.destination = place(selected)+"  /  Model unavailable"
		return false
	var row: Array = ROWS[selected]
	var size: Vector3 = item.get_meta("model_bounds")
	var yaw := deg_to_rad(float(row[3]))
	var pitch := deg_to_rad(float(row[4]))
	var length := size[size.max_axis_index()]
	var target := item.to_global(Vector3.UP*size.y*.49)
	var lens := 49.
	if selected==80:
		target = item.global_position+Vector3.UP*.374
		length = .77
		lens = 37.
	elif selected in [12,72,73]:
		# Small objects clear the front rail when viewed from above and farther back.
		lens = 16. if selected==12 else 18.
	elif selected==24:
		target.y += .09
	elif selected==51:
		target = item.global_position+Vector3.UP*1.29
	elif selected==55:
		target.y += 1.5
	elif selected==60:
		lens = 60.
	var offset := Vector3(0.,sin(pitch),cos(pitch)).rotated(Vector3.UP,yaw)
	var eye := target+offset*maxf(.31,length*row[5])
	eye.y = maxf(eye.y,guide.floor_at(eye)+.47)
	camera.position = eye
	camera.fov = lens
	camera.look_at(target)
	guide.last = eye
	guide.station = eye
	guide.subject = target
	return true
