extends Control

const GOLD := Color("ffcd79")
const ALERT := Color("fc8266")
const BONE := Color("fff3dc")
const BASE := Color("0e171be9")
const TYPE := preload("res://addons/phantom_camera/fonts/Nunito-Black.ttf")
var game
var mail
var track := 0
var target: Node3D
var guided_point := Vector3.INF
var caption := ""
var last_hp := 100
var hurt := 0.0
var timer := 0.0


func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _process(delta):
	if not game or not visible:
		return
	if game.hp<last_hp:
		hurt = .4
	last_hp = game.hp
	timer -= delta
	if timer<=0 or hurt>0:
		timer = .066
		hurt = maxf(hurt-delta,0)
		update_target()
		queue_redraw()


func update_target():
	target = null
	guided_point = Vector3.INF
	var player = game.player
	if game.yard.defense.active:
		var nearest := INF
		for enemy in game.yard.defense.attackers:
			if not is_instance_valid(enemy) or not enemy.visible or not game.targets.has(enemy):
				continue
			var distance: float = player.position.distance_squared_to(enemy.position)
			if distance<nearest:
				nearest=distance
				target=enemy
				caption=enemy.get_meta("enemy").capitalize()
		return
	if track==3 or game.car.driving:
		return
	if track==0 and game.director.acting:
		var goals: Array = game.story.goals()
		var task: Dictionary = game.story.active_guidance()
		if not goals.is_empty():
			guided_point=goals[0]
			caption=String({"wake":"Defend the gate","meet":"Meet your crew","inspect":"Current objective","report":"Report to your crew","build":"Improve a plot","first_bell":"Ring the bell","waybill":"Find the Dealer"}.get(task.get("stage",""),"Current objective"))
			if task.get("guided_quest","")=="act1_pilot_light" and task.get("stage","")=="inspect":
				caption = "Ask Randy" if game.story.engine_diagnostic_ready() else "Repair Randy"
			return
	if track==0 and mail:
		target=mail.nearest(300,true)
		if target:
			caption="Night Mail   %d/5"%mail.count()
			return
	if player.position.length()>75 or track==2:
		target=game.car
		caption="Find the truck"
	elif track==1 and not game.looted.has("locker"):
		target=game.get_parent().get_node("SupplyLocker")
		caption="Loot the locker"
	elif game.ticket.quest.stage=="inspect":
		var spot = game.story.locate("randy")
		if spot is Vector3:
			guided_point = spot
		caption = "Ask Randy" if game.story.engine_diagnostic_ready() else "Repair Randy"
	elif game.ticket.quest.stage in ["available","report"]:
		target=game.get_parent().get_node("Ticket")
		caption="Meet your crew"
	else:
		target=game.armory.bench
		caption="Weapon bench"


func _draw():
	if not game or game.news.reading() or game.modal or game.corridor.atlas.visible or game.overview.visible or game.pad.tab>=0:
		return
	if game.hp<=0:
		if game.front and game.front.state:
			return
		draw_rect(Rect2(Vector2.ZERO,size),Color("100805aa"))
		draw_string(TYPE,Vector2(0,size.y*.5),"DOWN IN THE DUST",HORIZONTAL_ALIGNMENT_CENTER,size.x,44,GOLD)
		draw_string(TYPE,Vector2(0,size.y*.5+45),"F9    Reload save or restart",HORIZONTAL_ALIGNMENT_CENTER,size.x,22,BONE)
		return
	if hurt>0:
		draw_rect(Rect2(Vector2.ZERO,size),Color(1,.12,.06,hurt*.42))
	if mail and mail.available():
		var pos:=Vector2(size.x*.5,size.y*.60)
		draw_rect(Rect2(pos-Vector2(113,19),Vector2(226,38)),BASE)
		draw_string(TYPE,pos+Vector2(-110,6),"Read Night Mail" if Front.touch else "E    Read Night Mail",HORIZONTAL_ALIGNMENT_CENTER,220,18,GOLD)
	if game.director.acting and track==0:
		return
	if (not guided_point.is_finite() and not is_instance_valid(target)) or game.armory.aiming:
		return
	var point: Vector3 = guided_point if guided_point.is_finite() else target.global_position
	var direction: Vector3 = game.player.global_basis.inverse()*(point-game.player.global_position)
	var angle := atan2(direction.x,-direction.z)
	var ink := ALERT if game.yard.defense.active else GOLD
	var center := Vector2(size.x-277,38)
	if Front.touch:
		# The mobile controls own the upper right. Move the compass away
		# from those real buttons; if the portrait rail is occupied, yield.
		center = Vector2(42,76 if size.x<size.y else 38)
		var card := Rect2(center-Vector2(22,20),Vector2(279,40))
		if card.end.x>size.x:
			return
		if game.front and game.front.thumbs:
			for item in game.front.thumbs.pads:
				var r: float = item.r*1.18
				if card.intersects(Rect2(item.at-Vector2.ONE*r,Vector2.ONE*r*2)):
					return
	draw_rect(Rect2(center-Vector2(22,20),Vector2(279,40)),BASE)
	draw_circle(center,15,ink,false,1,true)
	var points := PackedVector2Array()
	for v in [Vector2(0,-11),Vector2(7,8),Vector2(0,5),Vector2(-7,8)]:
		points.append(center+v.rotated(angle))
	draw_colored_polygon(points,ink)
	draw_string(TYPE,center+Vector2(26,6),caption,HORIZONTAL_ALIGNMENT_LEFT,165,17,BONE)
	draw_string(TYPE,center+Vector2(182,6),"%d m"%roundi(direction.length()),HORIZONTAL_ALIGNMENT_RIGHT,63,16,ink)
