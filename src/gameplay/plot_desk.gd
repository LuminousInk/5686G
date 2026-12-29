class_name PlotDesk
extends RefCounted

# Keys and taps on the plot page.
var plots
var screen := ""
var cursor := 0
var at := 0
# The page was opened from the map, so leaving it goes back there.
var from_map := false
var sure := false


func _init(owner_plots) -> void:
	plots = owner_plots


# The powerhouse sits tenth in the list but goes by name.
# Plots 1 to 4 outdoors, 0 for the powerhouse, 5 and 6 in the shed. The seven walls between them show none.
static func number(i: int) -> int:
	return i+1 if i<4 else maxi(0,i-7)


func title(i: int) -> String:
	return {"wall":plots.plan.plots[i].name,"power":"Powerhouse","major":plots.plan.plots[i].name}.get(plots.plan.plots[i].size,"Plot %d" % number(i))


func hint(i: int) -> String:
	var name := title(i)
	if plots.power.locked(i):
		return "%s    Opens at %d power" % [name,plots.plan.plots[i].needs]
	if not plots.sites[i].clear:
		return name+"    Clear and build"
	if not plots.sites[i].building:
		return name+"    Build"
	var why: String = plots.crew.blocked(i)
	return "%s    %s%s" % [name,plots.catalog[plots.sites[i].building].name,"    "+why if why else ""]


# B opens the board on the yard map; from there B again goes to placing pieces by hand.
func build_key() -> void:
	if plots.game.yard.selected>=0:
		plots.game.yard.select(-1)
	elif Thumbs.in_yard(plots.game):
		plots.game.overview.toggle()
	else:
		plots.game.yard.select(plots.game.yard.last)


func open(i: int, map := false) -> bool:
	at = i
	from_map = map
	sure = false
	cursor = 0 if plots.sites[i].building else first_choice(i)
	screen = "plot"
	plots.game.modal = "PLOT / %d" % (i+1)
	return true


# Select an achievable first story plot option without buying it.
func first_choice(i: int) -> int:
	if i!=0 or not plots.sites[i].clear or not plots.game.story.at("act1_timetable","build"):
		return 0
	var list: Array = plots.options(i)
	for n in list.size():
		if list[n].id=="salvage_yard" and plots.fault(i,list[n].id).is_empty():
			return n
	for n in list.size():
		if plots.fault(i,list[n].id).is_empty():
			return n
	return 0


func close() -> void:
	screen = ""
	plots.game.modal = ""
	if from_map:
		plots.game.overview.toggle()


func input_key(key: int) -> void:
	var site: Dictionary = plots.sites[at]
	var total: int = 1 if not site.clear else (1+plots.crew.need(at) if site.building else plots.options(at).size())
	match key:
		KEY_ESCAPE:
			close()
			return
		KEY_DOWN,KEY_S: cursor = posmod(cursor+1,total)
		KEY_UP,KEY_W: cursor = posmod(cursor-1,total)
		KEY_ENTER,KEY_KP_ENTER,KEY_E:
			if not site.clear:
				plots.clear_site(at)
				cursor = first_choice(at)
			elif site.building:
				if cursor>0:
					if not plots.crew.swap(at,cursor-1):
						plots.game.notify("Not during a raid" if plots.game.yard.defense.active else "Nobody else is free to work here")
				elif site.condition<1:
					plots.harm.pay(at)
				elif site.tier<3:
					plots.crew.rush(at)
			elif plots.build(at,plots.options(at)[cursor].id):
				cursor = 0
		KEY_C:
			if site.building and site.tier<3:
				site.auto = not site.auto
		KEY_X:
			if site.building:
				if plots.game.yard.defense.active:
					plots.game.notify("Not during a raid")
					return
				if sure and plots.demolish(at):
					cursor = 0
				sure = not sure and site.building!=""
				return
	sure = false
