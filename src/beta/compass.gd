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
	if track==0 and game.story.caption:
		target=game.story.marker
		caption=game.story.caption
		return
	if track==3 or game.car.driving:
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
		target=game.get_parent().get_node("Locomotive6")
		caption="Inspect No. 6"
	elif game.ticket.quest.stage in ["available","report"]:
		target=game.get_parent().get_node("Ticket")
		caption="Talk to Randy"
	else:
		target=game.armory.bench
		caption="Weapon bench"


func _draw():
	if not game or game.modal or game.corridor.atlas.visible or game.overview.visible or game.pad.tab>=0:
		return
	if game.hp<=0:
		draw_rect(Rect2(Vector2.ZERO,size),Color("100805aa"))
		draw_string(TYPE,Vector2(0,size.y*.5),"DOWN IN THE DUST",HORIZONTAL_ALIGNMENT_CENTER,size.x,44,GOLD)
		draw_string(TYPE,Vector2(0,size.y*.5+45),"F9    Reload save or restart",HORIZONTAL_ALIGNMENT_CENTER,size.x,22,BONE)
		return
	if hurt>0:
		draw_rect(Rect2(Vector2.ZERO,size),Color(1,.12,.06,hurt*.42))
	if mail and mail.available():
		var pos:=Vector2(size.x*.5,size.y*.60)
		draw_rect(Rect2(pos-Vector2(113,19),Vector2(226,38)),BASE)
		draw_string(TYPE,pos+Vector2(-110,6),"E    Read Night Mail",HORIZONTAL_ALIGNMENT_CENTER,220,18,GOLD)
	if not is_instance_valid(target) or game.armory.aiming:
		return
	var direction: Vector3 = game.player.global_basis.inverse()*(target.global_position-game.player.global_position)
	var angle := atan2(direction.x,-direction.z)
	var ink := ALERT if game.yard.defense.active else GOLD
	var center := Vector2(size.x-277,38)
	draw_rect(Rect2(center-Vector2(22,20),Vector2(279,40)),BASE)
	draw_circle(center,15,ink,false,1,true)
	var points := PackedVector2Array()
	for v in [Vector2(0,-11),Vector2(7,8),Vector2(0,5),Vector2(-7,8)]:
		points.append(center+v.rotated(angle))
	draw_colored_polygon(points,ink)
	draw_string(TYPE,center+Vector2(26,6),caption,HORIZONTAL_ALIGNMENT_LEFT,165,17,BONE)
	draw_string(TYPE,center+Vector2(182,6),"%d m"%roundi(direction.length()),HORIZONTAL_ALIGNMENT_RIGHT,63,16,ink)
