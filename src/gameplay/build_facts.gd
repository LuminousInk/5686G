class_name BuildFacts
extends RefCounted

# The words beside the build bar: price against what is held, power, a note, and what the edit and wire tools have in view.
# Phones get larger type. Lines wrap inside the column and stop where the panel stops.
var bar
var yard
var column := Rect2()
var pen := 0.0
var floor_line := 0.0


func _init(owner) -> void:
	bar = owner
	yard = owner.yard


# Type sizes in units: title, body, small.
static func type() -> Array:
	return [26,22,20] if Front.touch else [19,16,14]


static func wide(text: String, points: int) -> float:
	return HudArt.font().get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x


# One line of text, or a few when it is too long for the column. Returns false when there is no room left.
func say(text: String, units: int, fade := 1.0, most := 2) -> bool:
	if text.is_empty():
		return true
	var points := roundi(units*bar.unit())
	var step := HudArt.font().get_height(points)
	most = mini(most,int((floor_line-pen+points*.2)/step))
	if most<1:
		return false
	var base := Vector2(column.position.x,pen+HudArt.font().get_ascent(points))
	bar.draw_multiline_string_outline(HudArt.font(),base,text,HORIZONTAL_ALIGNMENT_LEFT,column.size.x,points,most,4,Color(HudArt.SHADOW,HudArt.SHADOW.a*fade))
	bar.draw_multiline_string(HudArt.font(),base,text,HORIZONTAL_ALIGNMENT_LEFT,column.size.x,points,most,Color(HudArt.INK,fade))
	pen += step*mini(most,maxi(1,roundi(HudArt.font().get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,column.size.x,points).y/step)))
	return true


# Held against needed, red where short. Wraps between materials, never inside one.
func price(cost: Dictionary, units: int) -> void:
	if bar.short_landscape() and cost.size()<=4:
		price_compact(cost,units)
		return
	var points := roundi(units*bar.unit())
	var step := HudArt.font().get_height(points)
	var x := column.position.x
	for key in cost:
		var held: int = yard.game.bag.count(key)
		var text := "%s %d/%d" % [key.get_slice("_",0).capitalize(),held,cost[key]]
		var span := wide(text,points)
		if x>column.position.x and x+span>column.end.x:
			x = column.position.x
			pen += step
		var at := Vector2(x,pen+HudArt.font().get_ascent(points))
		bar.draw_string_outline(HudArt.font(),at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,points,4,HudArt.SHADOW)
		bar.draw_string(HudArt.font(),at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,points,HudArt.ALARM if held<cost[key] else HudArt.INK)
		x += span+16*bar.unit()
	pen += step


# Two columns keep every material visible before the settlement status row.
# Compact labels preserve the resource name, held and needed count.
func price_compact(cost: Dictionary, units: int) -> void:
	var points := roundi(units*bar.unit())
	var step := HudArt.font().get_height(points)
	var gap: float = 4*bar.unit()
	var cell := (column.size.x-gap)*.5
	var i := 0
	for key in cost:
		var held: int = yard.game.bag.count(key)
		var label: String = {"circuitry":"Circ.","rubber":"Rub."}.get(key,key.get_slice("_",0).capitalize())
		var text := "%s %d/%d" % [label,held,cost[key]]
		var fitted := maxi(8,floori(points*minf(1.,(cell-4.)/wide(text,points))))
		var at := Vector2(column.position.x+(i%2)*(cell+gap),pen+floori(i/2.)*step+HudArt.font().get_ascent(points))
		bar.draw_string_outline(HudArt.font(),at,text,HORIZONTAL_ALIGNMENT_LEFT,cell,fitted,4,HudArt.SHADOW)
		bar.draw_string(HudArt.font(),at,text,HORIZONTAL_ALIGNMENT_LEFT,cell,fitted,HudArt.ALARM if held<cost[key] else HudArt.INK)
		i += 1
	pen += ceili(i/2.)*step


# Pieces an attack has marked.
static func worn(owner) -> int:
	var count := 0
	for body in owner.placed.values():
		count += int(body.get_meta("hp")<owner.specs[body.get_meta("piece")].max_hp)
	return count


# [words, needs attention]
static func status(owner) -> Array:
	var sum := {"made":0,"used":0,"dark":0,"water":0,"guard":0,"beds":0}
	for body in owner.placed.values():
		var spec: Dictionary = owner.specs[body.get_meta("piece")]
		var live: bool = body.get_meta("powered",false)
		sum.made += int(spec.power_produced)
		sum.beds += int(spec.id=="bed")
		if live or not spec.power_used:
			sum.used += int(spec.power_used)
			sum.water += int(spec.water_per_day)
			sum.guard += int(spec.defense_rating)
		else:
			sum.dark += 1
	var list := [["SIZE %d/%d" % [owner.placed.size(),BuildBook.LIMIT],owner.placed.size()>=BuildBook.LIMIT],
		["POWER %d/%d" % [sum.used,sum.made],false],["DEFENCE %d" % sum.guard,false],["WATER %d" % sum.water,false],["BEDS %d" % sum.beds,false]]
	if sum.dark:
		list.append(["%d UNPOWERED" % sum.dark,true])
	var hurt := worn(owner)
	if hurt:
		list.append(["%d DAMAGED" % hurt,true])
	return list


func draw(area: Rect2) -> void:
	column = area
	pen = area.position.y
	floor_line = area.end.y
	var rows := keys()
	if rows:
		floor_line -= rows.size()*17*bar.unit()
	var size := type()
	if yard.hand.tool=="place":
		piece(size)
	else:
		say("EDIT" if yard.hand.tool=="edit" else "WIRING",size[0])
		for line in tool_lines():
			say(line,size[1],.9)
	for i in rows.size():
		HudArt.write(bar,Vector2(column.position.x,area.end.y-((rows.size()-1-i)*17+3)*bar.unit()),rows[i],roundi(13*bar.unit()*minf(1,column.size.x/wide(rows[i],roundi(13*bar.unit())))),.6)


func piece(size: Array) -> void:
	var id: String = yard.hand.current()
	var spec: Dictionary = yard.specs[id]
	say(spec.name.to_upper(),size[0],1.0,1)
	var kept: int = yard.edit.stock.get(id,[]).size()
	if yard.hand.carried():
		say("Moving, no cost",size[1])
	elif kept:
		say("In stock %d, no cost" % kept,size[1])
	else:
		price(spec.cost,size[1])
	var stats := PackedStringArray()
	if not Front.touch:
		stats.append("HP %d" % spec.max_hp)
	if spec.power_used:
		stats.append("Uses %d power" % spec.power_used)
	if spec.power_produced:
		stats.append("Gives %d power" % spec.power_produced)
	if spec.defense_rating and not Front.touch:
		stats.append("Defence %d" % spec.defense_rating)
	say("   ".join(stats),size[1],.85,1)
	say(spec.get("note","") if spec.get("note") else "",size[2],.75)


func tool_lines() -> Array:
	var point: Vector3 = yard.hand.target
	if yard.hand.tool!="edit":
		return ["One feed for each consumer.","A line reaches 14 m. Pylons extend it."]
	if not yard.placed.has(point):
		return ["Aim at a piece"]+(["%d damaged   ·   Fix them all at once" % worn(yard)] if worn(yard) else [])
	return ["Scrap gives   "+prices(yard.edit.refund(point)),"Repair costs   "+prices(yard.edit.repair_price(point)),"Store keeps it, free to place again"]


func keys() -> Array:
	if Front.touch or bar.size.x<=1000:
		return []
	return {"place":["Q E  Turn   Wheel  Piece   1-4 6  Group","T  %s   Right click  Edit   Y  Wire   Z  Undo" % ("Snap" if yard.hand.free else "Free")],
		"edit":["Click  Move   C  Store   X  Scrap","F  Repair   G  Fix all   Z  Undo   Right click  Build"],"wire":["Click  Link or cut","Right click  Edit   Esc  Back"]}[yard.hand.tool]


static func prices(list: Dictionary) -> String:
	var text := ""
	for key in list:
		text += "%s %d  " % [key.get_slice("_",0).capitalize(),list[key]]
	return text if text else "nothing"
