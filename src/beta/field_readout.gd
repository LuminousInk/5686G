extends RefCounted

# A small, retained railway ticket for the desktop host. Keep the entire
# instrument to the left of the sight, even as the gun moves into aim.
const PRESS := preload("res://beta/letterpress.gd")
const PAPER := Color("11242aed")
const STUB := Color("0b181de8")
const LIGHT := Color("fff0cf")
const INK := Color("afc8c1")
const DANGER := Color("ff845c")
const W := 292.0
const H := 94.0
const PERFORATION := 188.0
const WIDTH := 163.0
var hud
var scale := 1.0
var small := false
var tiny := false
var panel := Rect2()
var food := Rect2()
var notices := {}
var styles := {}
var driving := false
var showing := false
var parked := false
var skid_until := 0
var assault := []


func _init(owner) -> void:
	hud = owner
	hud.printed.clear()
	for key in hud.labels:
		var label: Label = hud.labels[key]
		var plain: bool = key=="prompt"
		label.add_theme_font_override("font",PRESS.BOLD if plain or key=="notice" else PRESS.TITLE)
		label.add_theme_constant_override("outline_size",5 if plain else 0)
		label.add_theme_color_override("font_color",LIGHT)
		label.add_theme_color_override("font_outline_color",Color("081315c0"))


func tint(id: String, ink: Color) -> void:
	if styles.get(id)!=ink:
		hud.labels[id].add_theme_color_override("font_color",ink)
		styles[id]=ink


func item(id: String, text: String, x: int, y: int, width: int, points: int, ink: Color, side := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	tint(id,ink)
	hud.put(id,text if showing else "",panel.position+Vector2(x,y)*scale,width*scale,roundi(points*scale),side)


func update(size: Vector2, game, count: String, supply: String, unit: float) -> void:
	driving = game.car.driving
	showing = game.modal.is_empty()
	var stopped: bool = driving and game.car.hp>0 and not Front.touch and absf(game.car.pace())<(2.2 if parked else 1.4)
	if parked!=stopped:
		parked = stopped
		hud.art.queue_redraw()
	var pixels: float = hud.get_viewport().get_screen_transform().x.length()
	tiny = size.x*pixels<460
	var narrow: bool = size.x*pixels<=760
	if narrow!=small:
		small = narrow
		hud.labels.notice.add_theme_font_override("font",PRESS.TITLE if small else PRESS.BOLD)
	# Restrict the footprint at all window shapes. Render slightly larger
	# type when a sub-720p window is sampling the 1280-wide logical canvas.
	var gain := 1.39 if tiny else 1.19 if small else 1.0
	scale = minf(size.x*.319/W,unit*(gain if game.yard.selected<0 else 1.0))
	var edge := roundf((15 if small else 22)*scale)
	panel = Rect2(edge,roundf(size.y-edge-H*scale),W*scale,H*scale)
	hud.art.left = panel
	hud.art.right = Rect2()
	food = Rect2()
	var vital := DANGER if hud.art.health<.30 else LIGHT
	var ammo := DANGER if count.begins_with("0/") else PRESS.GOLD
	var reserve := "%d caps"%game.bag.count("caps")
	item("hp","HP %d"%game.hp,15,4,78,27 if small else 23,vital)
	item("ap","Hull %d"%game.car.hp if driving else "AP %d"%game.ap,102,4,82,27 if small and not driving else 23,LIGHT)
	item("caps",reserve,192,64,96,21 if small else 17,INK,HORIZONTAL_ALIGNMENT_CENTER)
	var tag: String = traction(game.car) if driving else game.weapon.name.to_upper()
	item("weapon",tag,192,4,96,21 if small else 17,DANGER if driving and tag=="SLIDING" else INK,HORIZONTAL_ALIGNMENT_CENTER)
	var points := (19 if count.length()>8 else 22) if driving else (28 if count.length()>6 else 33)
	item("ammo",count,190,26 if driving else 22,100,points,ammo,HORIZONTAL_ALIGNMENT_CENTER)
	item("supplies",supply.replace("H) Eat ","H   Eat   ×"),15,-33,135,21 if small else 19,LIGHT)
	if supply and showing:
		food = Rect2(panel.position-Vector2(0,36)*scale,Vector2(112,32)*scale)


# The driver sees loss of grip on the speedometer, which keeps the
# alert clear of the road and the route marker.
func traction(car) -> String:
	var now := Engine.get_physics_frames()
	var wet := false
	for wheel: TruckWheel in car.wheels:
		if wheel.grounded:
			wet = wet or wheel.wet>.3
			if wheel.slip>2:
				skid_until = now+15
	if now<skid_until and absf(car.pace())>2:
		return "SLIDING"
	return "WET ROAD" if wet else "SPEED"


# One persistent line for the whole defense. The lane order matches the
# map from west to east. Aiming at an attacker keeps the other gates visible.
func lanes(defense) -> float:
	var next := []
	if defense and defense.active:
		next = defense.counts()
		next.append(0 if defense.scripted else defense.completed+1)
	if next!=assault:
		assault = next
		hud.art.queue_redraw()
	return (60. if small else 48.) if assault else 0.


func raid(on: HudArt) -> void:
	var zoom := on.unit*(1.21 if small else 1.0)
	on.draw_set_transform(Vector2(22,18)*on.unit,0,Vector2.ONE*zoom)
	var names := ["W","S","E"] if small else ["WEST","SOUTH","EAST"]
	var total := 72. if small else 98.
	var label := "WAVE %d"%assault[3] if assault[3] else "RAID"
	on.draw_rect(Rect2(0,0,84+3*total,40),PAPER)
	on.draw_rect(Rect2(0,0,3,40),PRESS.GOLD)
	PRESS.label(on,PRESS.TITLE,label,4,27,21,PRESS.GOLD,80,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 3:
		var amount: int = assault[[1,2,0][i]]
		var left := 84+i*total
		on.draw_line(Vector2(left,9),Vector2(left,31),PRESS.RULE,2)
		PRESS.label(on,PRESS.TITLE,names[i],left+10,27,21,LIGHT if amount>0 else INK)
		PRESS.label(on,PRESS.TITLE,str(amount),left+total-36,28,24,DANGER if amount>0 else INK,26,HORIZONTAL_ALIGNMENT_RIGHT)
	on.draw_set_transform(Vector2.ZERO,0)


func notice_points() -> int:
	return 32 if tiny else 26 if small else 17


func notify(id: String, text: String, at: Vector2, width: float, points: int, middle := false) -> void:
	var align := HORIZONTAL_ALIGNMENT_CENTER if middle else HORIZONTAL_ALIGNMENT_LEFT
	var before = hud.printed.get(id)
	var label: Label = hud.labels[id]
	var moved := label.position!=at.round()
	hud.put(id,text,at,width,points,align)
	if not moved and before==hud.printed[id]:
		return
	hud.art.queue_redraw()
	if not text:
		notices.erase(id)
		return
	var face := label.get_theme_font("font")
	var measured := face.get_multiline_string_size(label.text,align,width,points).ceil()
	var wide := maxf(92.0 if middle else 0.0,measured.x)
	var high := measured.y+maxi(label.get_line_count()-1,0)*label.get_theme_constant("line_spacing")
	var x := roundf(at.x+(width-wide)*.5) if middle else roundf(at.x)
	var u: float = hud.art.unit
	notices[id]=Rect2(x,roundf(at.y),wide,high).grow_individual(14*u,7*u,14*u,7*u)


func paint(on: HudArt) -> void:
	if not showing:
		return
	on.draw_set_transform(panel.position,0,Vector2.ONE*scale)
	var outline := PackedVector2Array([Vector2.ZERO,Vector2(W-10,0),Vector2(W,10),Vector2(W,H),Vector2(0,H)])
	on.draw_colored_polygon(outline,PAPER)
	on.draw_rect(Rect2(0,0,3,H),DANGER if on.health<.30 else PRESS.GOLD)
	on.draw_rect(Rect2(PERFORATION+1,10,W-PERFORATION-1,H-10),STUB)
	on.draw_dashed_line(Vector2(PERFORATION,4),Vector2(PERFORATION,H-4),PRESS.RULE,1.5,4)
	on.draw_line(Vector2(15,54),Vector2(177,54),PRESS.RULE,1)
	rule(on,Vector2(15,36),76,on.health,DANGER if on.health<.30 else PRESS.GOLD)
	rule(on,Vector2(102,36),75,on.energy,Color("9dcfbd"))
	compass(on)
	if driving and on.drive:
		vehicle(on)
		if parked:
			controls(on)
	on.draw_set_transform(Vector2.ZERO,0)
	if assault:
		raid(on)
	if food.has_area():
		on.draw_rect(food,PAPER)
		on.draw_rect(Rect2(food.position,Vector2(3*scale,food.size.y)),DANGER)
	for id in notices:
		var box: Rect2 = notices[id]
		on.draw_rect(box,PAPER)
		if id=="notice":
			on.draw_rect(Rect2(box.position,Vector2(3*on.unit,box.size.y)),PRESS.GOLD)
		elif on.foe>=0:
			var rail := Rect2(box.position.x,box.end.y,box.size.x,4*on.unit)
			on.draw_rect(rail,STUB)
			on.draw_rect(Rect2(rail.position,Vector2(rail.size.x*clampf(on.foe,0,1),rail.size.y)),DANGER)


# A continuous gauge with four fine witness marks. The fill preserves values
# below the first division and reads clearly against a bright horizon.
func rule(on: HudArt, at: Vector2, width: float, amount: float, color: Color) -> void:
	on.draw_rect(Rect2(at,Vector2(width,7)),PRESS.RULE)
	on.draw_rect(Rect2(at,Vector2(width*clampf(amount,0,1),7)),color)
	for i in range(1,5):
		on.draw_rect(Rect2(at+Vector2(roundf(width*i/5.0),0),Vector2(1.5,7)),PAPER)


func compass(on: HudArt) -> void:
	var half := WIDTH*.5
	var reach := deg_to_rad(64)
	var mid := 15+half
	for i in 24:
		var away := wrapf(i*TAU/24-on.heading,-PI,PI)
		var x := roundf(mid+half*away/reach)
		if absf(away)>reach:
			continue
		if i%3==0:
			if absf(away)<reach*.91:
				PRESS.label(on,PRESS.TITLE,HudArt.POINTS[i/3],x-16,82,19 if small else 16,LIGHT,32,HORIZONTAL_ALIGNMENT_CENTER)
		else:
			on.draw_rect(Rect2(x,73,1.5,6),INK)
	on.draw_colored_polygon(PackedVector2Array([Vector2(mid-5,55),Vector2(mid+5,55),Vector2(mid,62)]),PRESS.GOLD)
	for way in on.threats:
		var away := wrapf(way-on.heading,-PI,PI)
		if absf(away)<=reach:
			var x := mid+away/reach*half
			on.draw_rect(Rect2(x-2,56,4,9),DANGER)
	if on.goal!=null:
		var away := clampf(wrapf(float(on.goal)-on.heading,-PI,PI),-reach,reach)
		PRESS.star(on,Vector2(mid+away/reach*half,61),6,PRESS.GOLD)


func vehicle(on: HudArt) -> void:
	on.draw_rect(Rect2(0,-44,W,40),PAPER)
	PRESS.label(on,PRESS.TITLE,"BOOST",14,-27,15,INK)
	PRESS.label(on,PRESS.TITLE,"HEAT",110,-27,15,INK)
	PRESS.label(on,PRESS.TITLE,"BOMB",207,-27,15,INK)
	rule(on,Vector2(14,-20),72,on.drive[0],PRESS.GOLD)
	rule(on,Vector2(110,-20),72,on.drive[2],DANGER if on.drive[3] or on.drive[2]>.8 else PRESS.GOLD)
	rule(on,Vector2(207,-20),72,on.drive[4],PRESS.GOLD if on.drive[4]>=1 else INK)


# Match the driver's instrument. The road and gun stay clear, including
# on the first frame before the driver knows how to leave the siding.
func controls(on: HudArt) -> void:
	on.draw_set_transform(Vector2(on.size.x-panel.end.x,panel.position.y-44*scale),0,Vector2.ONE*scale)
	on.draw_rect(Rect2(0,0,W,H+44),PAPER)
	on.draw_rect(Rect2(W-3,0,3,H+44),PRESS.GOLD)
	on.draw_dashed_line(Vector2(151,8),Vector2(151,130),PRESS.RULE,1.5,4)
	var x := 13
	for column in [[["WASD","Drive"],["SHIFT","Boost"],["SPACE","Brake"],["E","Exit"]],[["C","View"],["F","Lamps"],["LMB","Guns"],["RMB","Bomb"]]]:
		var y := 28
		for row in column:
			PRESS.label(on,PRESS.TITLE,row[0],x,y,21 if small else 18,PRESS.GOLD)
			PRESS.label(on,PRESS.TITLE,row[1],x+61,y,21 if small else 19,LIGHT)
			y += 30
		x += 150
