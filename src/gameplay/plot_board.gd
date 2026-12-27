class_name PlotBoard
extends RefCounted

# Plots on the yard map. Tap one, or press its number, to open it.
var map
var game
var spots := []


func setup(owner_map, session) -> void:
	map = owner_map
	game = session


func draw() -> void:
	spots.clear()
	var plots = game.plots
	var unit := maxf(1,map.size.y/720)
	for i in plots.sites.size():
		var plot: Dictionary = plots.plan.plots[i]
		var site: Dictionary = plots.sites[i]
		var shut: bool = plots.power.locked(i)
		var tone: Color = Color(HudArt.INK,.5) if shut else Color("ff6948") if i in plots.power.dark else HudArt.INK
		for area in plots.areas(i):
			var half: Vector3 = area[1]*.5
			var outline := PackedVector2Array()
			for corner in [Vector3(-1,0,-1),Vector3(1,0,-1),Vector3(1,0,1),Vector3(-1,0,1)]:
				outline.append(map.project(area[0]*(corner*half)))
			map.draw_colored_polygon(outline,Color(tone,.08 if site.building or shut else .26))
			outline.append(outline[0])
			map.draw_polyline(outline,map.INK,5,true)
			map.draw_polyline(outline,tone,2,true)
		var centre: Vector2 = map.project(plots.place(i).origin)
		if plot.size=="wall":
			map.draw_circle(centre,12*unit,map.INK)
			for n in 3:
				map.draw_circle(centre+Vector2((n-1)*7*unit,0),2.6*unit,tone if n<site.tier else Color(tone,.25))
		elif shut:
			map.draw_circle(centre,15*unit,map.INK)
			bolt(centre-Vector2(0,5*unit),6*unit,tone)
			HudArt.write(map,centre+Vector2(-15*unit,11*unit),str(int(plot.needs)),roundi(12*unit),1,30*unit,HORIZONTAL_ALIGNMENT_CENTER)
		elif site.building:
			var spec: Dictionary = plots.catalog[site.building]
			var art := PlotBuild.flag(spec.faction,plots.plan.factions[spec.faction])
			var wide := (46 if plot.size in ["large","major"] else 28)*unit
			map.draw_texture_rect(art,Rect2(centre-Vector2(wide*.5,wide/3),Vector2(wide,wide*2/3)),false)
			for n in 3:
				var dot := centre+Vector2((n-1)*9*unit,wide/3+7*unit)
				map.draw_circle(dot,3.6*unit,map.INK)
				map.draw_circle(dot,2.6*unit,tone if n<site.tier else Color(tone,.25))
		else:
			map.draw_circle(centre,13*unit,map.INK)
			if plot.size=="power":
				bolt(centre,9*unit,tone)
				spots.append(centre)
				continue
			HudArt.write(map,centre+Vector2(-13*unit,6*unit),str(PlotDesk.number(i)),roundi(17*unit),1,26*unit,HORIZONTAL_ALIGNMENT_CENTER)
		spots.append(centre)


func bolt(at: Vector2, tall: float, tone: Color) -> void:
	map.draw_colored_polygon(PackedVector2Array([at+Vector2(.25,-1)*tall,at+Vector2(-.55,.15)*tall,at+Vector2(-.05,.15)*tall]),tone)
	map.draw_colored_polygon(PackedVector2Array([at+Vector2(-.25,1)*tall,at+Vector2(.55,-.15)*tall,at+Vector2(.05,-.15)*tall]),tone)


func click(at: Vector2) -> void:
	var best := 46.0*maxf(1,map.size.y/720)
	var pick := -1
	for i in spots.size():
		if spots[i].distance_to(at)<best:
			best = spots[i].distance_to(at)
			pick = i
	if pick>=0:
		open(pick)


func open(i: int) -> void:
	map.toggle()
	game.plots.desk.open(i,true)


func input_key(key: int) -> void:
	if key==KEY_B:
		map.toggle()
		game.yard.select(game.yard.last)
	elif key>=KEY_0 and key<=KEY_9:
		for i in game.plots.sites.size():
			if PlotDesk.number(i)==key-KEY_0:
				open(i)
				return
