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


func hint(i: int) -> String:
	if not plots.sites[i].clear:
		return "Plot %d    Clear and build" % (i+1)
	return "Plot %d    %s" % [i+1,plots.catalog[plots.sites[i].building].name if plots.sites[i].building else "Build"]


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
	cursor = maxi(0,int(plots.sites[i].tier)-1) if plots.sites[i].building else 0
	screen = "plot"
	plots.game.modal = "PLOT / %d" % (i+1)
	return true


func close() -> void:
	screen = ""
	plots.game.modal = ""
	if from_map:
		plots.game.overview.toggle()


func input_key(key: int) -> void:
	var site: Dictionary = plots.sites[at]
	var total: int = 1 if not site.clear else (3 if site.building else plots.options(at).size())
	match key:
		KEY_ESCAPE:
			close()
			return
		KEY_DOWN,KEY_S: cursor = posmod(cursor+1,total)
		KEY_UP,KEY_W: cursor = posmod(cursor-1,total)
		KEY_ENTER,KEY_KP_ENTER,KEY_E:
			if not site.clear:
				plots.clear_site(at)
				cursor = 0
			elif site.building:
				if not plots.upgrade(at) and site.tier<3:
					plots.game.notify("Not during a raid" if plots.game.yard.defense.active else "Not enough materials")
				cursor = int(site.tier)-1
			elif plots.build(at,plots.options(at)[cursor].id):
				cursor = 0
		KEY_C:
			if site.building:
				site.auto = not site.auto
		KEY_X:
			if site.building:
				if sure and plots.demolish(at):
					cursor = 0
				sure = not sure and site.building!=""
				return
	sure = false
