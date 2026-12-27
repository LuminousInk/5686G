extends Node

# The last northbound mail train. Files can be found in any order.
const FILE := "night_mail"
const ROUTE := {
	"mission":[[56,0,-28],"01   /   THE BELL","Twelve children hid under the choir benches. I rang the bell for a funeral and walked them out in pairs behind an empty coffin. Meet us at the river.\n\nSister Luz"],
	"river_walk":[[-42.4,.38,11],"02   /   THE BOATMAN","The skiff sits low with thirteen aboard. We took the restaurant doors off their hinges and floated the bags behind us. Left the doors on the bank for the next lot.\n\nTomás"],
	"capitol":[[-51,0,-64],"03   /   A FALSE MANIFEST","Freight order 608. Strike the passenger count. Enter twelve sacks of seed and one pallet of hymnals. If the Rangers ask, I signed for the lot myself.\n\nA. Garza, night clerk"],
	"stockyards":[[-2,0,25],"04   /   CATTLE CAR","They checked the cars for cattle fever. Never looked in the hay. The smallest girl held a calf quiet the whole time. I gave her my lantern when they switched us east.\n\nJ. Bell"],
	"dealey":[[92,0,-11],"05   /   END OF THE LINE","All thirteen made it down the service stairs before the sirens. There's a light in the tunnel each night now. Three short flashes for a train. One long one for home.\n\nStation watch"]
}
var game
var ledger:=preload("res://beta/ledger.gd").new()
var boxes := {}
var mail_open := false
const Media = preload("res://beta/media.gd")
const Streets = preload("res://beta/streets.gd")
var chime := AudioStreamPlayer.new()


func setup(session):
	game=session
	chime.stream=Media.sound("loot")
	for id in ROUTE:
		Media.sound(id)
	game.corridor.sectors.prepare_sector = Streets.prepare.bind(game.corridor.sectors,ROUTE)
	game.corridor.sectors.sector_started.connect(build)


func recovered(id: String) -> bool:
	return game.saves.deltas.sectors.get(id,{}).has(FILE)


func count() -> int:
	var n:=0
	for id in ROUTE:
		n+=int(recovered(id))
	return n


func build(id, entries):
	if not ROUTE.has(id):
		return
	var w=game.corridor
	var root: Node3D=w.sectors.loaded[id]
	var first: Dictionary = entries[0]
	var dressing:=Node3D.new()
	var spec:Dictionary=w.resolver.spec("landmark.city_ruin",Vector3.ONE,Color.WHITE,"Station approach")
	w.resolver.tag(dressing,spec,"")
	root.add_child(dressing)
	Streets.mount(dressing,first.furniture,w.sectors.steps)
	w.sectors.steps.append(add_box.bind(id,root,first.mail_point))


func add_box(id: String, root: Node3D, at: Vector3) -> void:
	var w = game.corridor
	var mail:Dictionary=w.resolver.spec("prop.military_crate",Vector3(.84,.86,.52),Color("284441"),"Night mail")
	mail.instance_id=FILE
	var box:Node3D=w.resolver.create(mail)
	box.set_meta("sector_id",id)
	root.add_child(box)
	box.global_position=at
	boxes[id]=box
	if box.get_meta("placeholder_pending"):
		w.sectors.steps.append(dress_box.bind(box))
	w.sectors.steps.append(finish_box.bind(id,box))


func finish_box(id: String,box: Node3D) -> void:
	mark(box,recovered(id))
	var sound:=AudioStreamPlayer3D.new()
	var stream:AudioStreamWAV=Media.sound(id)
	stream.loop_end=stream.data.size()/2
	stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	sound.stream=stream
	sound.unit_size=11
	sound.max_distance=75
	sound.volume_db=-3
	sound.position=Vector3(-4,3,-4)
	box.add_child(sound)
	sound.play()


func dress_box(box):
	var root=box.get_node("VisualRoot")
	for y in [.06,.65,.86]:
		game.yard.block(root,Vector3(.88,.05,.56),Vector3(0,y,0),Color("373128"))
	for x in [-.34,.34]:
		game.yard.block(root,Vector3(.046,.78,.55),Vector3(x,.42,0),Color("674c26"))
	var sign:=Label3D.new()
	sign.text="NIGHT MAIL"
	sign.position=Vector3(0,.46,.272)
	sign.font=preload("res://addons/phantom_camera/fonts/Nunito-Black.ttf")
	sign.pixel_size=.0021
	sign.font_size=40
	sign.modulate=Color("ffde90")
	sign.outline_size=0
	sign.visibility_range_end=32
	root.add_child(sign)
	var beacon:=MeshInstance3D.new()
	beacon.name="Beacon"
	var shape:=CylinderMesh.new()
	shape.top_radius=.047
	shape.bottom_radius=.047
	shape.height=.09
	beacon.mesh=shape
	beacon.position=Vector3(.3,.926,0)
	var lens:=StandardMaterial3D.new()
	lens.emission_enabled=true
	lens.emission=Color("ffad39")
	lens.emission_energy_multiplier=4
	beacon.material_override=lens
	root.add_child(beacon)


func mark(box,done):
	var lens=box.get_node_or_null("VisualRoot/Beacon")
	if lens:
		lens.visible=not done


func nearest(radius:float,unread:=false) -> Node3D:
	var best:Node3D
	for id in boxes:
		var box=boxes[id]
		if not is_instance_valid(box) or box.is_queued_for_deletion() or (unread and recovered(id)):
			continue
		var d:float=box.global_position.distance_to(game.player.global_position)
		if d<radius:
			best=box
			radius=d
	return best


func available() -> Node3D:
	if game.hp<=0 or game.car.driving or game.yard.selected>=0 or game.modal or game.overview.visible or game.corridor.atlas.visible:
		return null
	var box:=nearest(3.25)
	if not box:
		return null
	var eye:Camera3D=game.player.camera
	var point:=box.global_position+Vector3.UP*.68
	if eye.global_position.direction_to(point).dot(-eye.global_basis.z)<.63:
		return null
	return box if game.ray(eye.global_position,point,[game.player.get_rid()]).get("collider")==box else null


func read_mail() -> bool:
	var box:=available()
	if not box:
		return false
	var id:String=box.get_meta("sector_id")
	var receipt:="Filed earlier"
	if not recovered(id):
		var last:=count()==4
		var amount:=60 if last else 10
		if not game.bag.exchange({"caps":amount}):
			game.notify("Make room for the courier fee")
			return false
		game.progress.gain(amount)
		game.saves.deltas.record(id,FILE,{"kind":"looted"})
		mark(box,true)
		receipt="+%d caps     +%d XP"%[amount,amount]
		chime.play()
	ledger.show_file(ROUTE.keys().find(id),receipt)
	return true


func close_mail():
	ledger.hide()
	game.player.set_paused(false)
	game.modal=""
	mail_open=false
