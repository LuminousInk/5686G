class_name PlotCrew
extends RefCounted

# Who works in which building, how the yard feels about it, and how the buildings grow by themselves.
# Seconds of play a fully crewed building takes to its next tier in a settled yard. A raid held is worth a big share.
const SECONDS := [0,600,1200]
const HELD := [0,100,50]
const ARRIVAL := 75.0
const GOOD := 75
const LOW := 50
var plots
var game
var book: Dictionary
var life: CrewLife
var clock := 0
var mood: PlotMood
var coming := 0.0
var tended := -100
# When each site last went up a tier, so the crew are seen finishing it off.
var raised := {}


func _init(owner_plots) -> void:
	plots = owner_plots
	game = plots.game
	book = game.data("buildings/crews")
	life = CrewLife.new(self)
	mood = PlotMood.new(self)


# Rows for the people list, so a settler is drawn, talks and takes shelter like anyone else.
static func settlers(records: Array) -> Array:
	return records.map(func(row): return {"id":row.id,"name":row.name,"look":row.look,"settler":true,"talk":["folk","hand"],
		"spots":[{"at":row.at,"face":0,"clip":"idle"}],"raid":{"at":row.at,"face":0,"clip":row.clip}})


func need(i: int) -> int:
	var site: Dictionary = plots.sites[i]
	if not site.building or plots.plan.plots[i].size=="wall":
		return 0
	return int(site.tier) if plots.plan.plots[i].size=="major" else mini(2,int(site.tier))


func where(id: String) -> int:
	for i in plots.sites.size():
		if id in plots.sites[i].crew:
			return i
	return -1


func hired(id: String) -> bool:
	return where(id)>=0


func working() -> Array:
	var found := []
	for i in plots.sites.size():
		if plots.sites[i].building:
			found.append_array(plots.sites[i].crew)
	return found


# Townsfolk and envoys take work by themselves. The doctor and the mechanic wait until the first act is over, or until asked.
func willing(id: String, asked := false) -> bool:
	return id in book.hands or id.begins_with("envoy_") or book.settlers.any(func(row): return row.id==id) or (id in book.specialists and (asked or game.story.has("act1_complete")))


func fit(id: String, i: int) -> int:
	var spec: Dictionary = plots.catalog[plots.sites[i].building]
	var job: Dictionary = book.jobs[spec.id]
	if id in job.fits:
		return 4
	if id=="envoy_"+spec.faction:
		return 3
	return 2 if book.settlers.any(func(row): return row.id==id and row.knack==job.knack) else 1


func person_name(id: String) -> String:
	for row in game.people.cast:
		if row.id==id:
			return row.name
	return id.capitalize()


# Fill every empty place with the best person who has none. Nobody already at work is moved.
func fill() -> void:
	# A plot rebuilt from the ground up needs fewer hands than the old building left waiting.
	for i in plots.sites.size():
		if plots.sites[i].building:
			plots.sites[i].crew = plots.sites[i].crew.slice(0,need(i))
	if not game.people or not game.people.is_inside_tree():
		return
	game.people.refresh()
	for site in plots.sites:
		site.crew = site.crew.filter(func(id): return game.people.here.has(id))
	var order := range(plots.sites.size())
	order.sort_custom(func(a,b): return rank(a)<rank(b))
	var busy := working()
	for i in order:
		while plots.sites[i].crew.size()<need(i):
			var best := ""
			for id in game.people.here:
				if id not in busy and willing(id) and (best.is_empty() or fit(id,i)>fit(best,i)):
					best = id
			if best.is_empty():
				break
			put(best,i)
			busy.append(best)


func rank(i: int) -> int:
	return i if plots.plan.plots[i].size!="power" else -1


func put(id: String, i: int) -> void:
	var from := where(id)
	if from>=0:
		plots.sites[from].crew.erase(id)
	plots.sites[i].crew.append(id)


# The desk: hand this place to the next person. Whoever had it takes the other's place, if there was one.
func swap(i: int, slot: int) -> bool:
	if game.yard.defense.active or slot<0 or slot>=need(i):
		return false
	var crew: Array = plots.sites[i].crew
	var old: String = crew[slot] if slot<crew.size() else ""
	var list: Array = game.people.here.keys().filter(func(id): return willing(id,true) and (id==old or id not in crew))
	list.sort()
	if list.is_empty() or list==[old]:
		return false
	var fresh: String = list[(list.find(old)+1)%list.size()]
	var from := where(fresh)
	if from>=0:
		var other: Array = plots.sites[from].crew
		if old:
			other[other.find(fresh)] = old
		else:
			other.erase(fresh)
	if slot<crew.size():
		crew[slot] = fresh
	else:
		crew.append(fresh)
	mood.measure()
	return true


func share(i: int) -> float:
	return float(plots.sites[i].crew.size())/maxi(1,need(i))


# How much of its stores a building brings in: half with nobody there, and half again when the yard is miserable.
func output(i: int) -> float:
	return 1.0 if need(i)==0 else lerpf(.5,1.0,minf(1,share(i)))*(.5 if mood.level<LOW else 1.0)


# One plain line on what is holding a building back, or nothing.
func blocked(i: int) -> String:
	var site: Dictionary = plots.sites[i]
	if not site.building:
		return ""
	if site.condition<1:
		var state := "%s, %d%% mended" % ["Wrecked" if plots.harm.wrecked(i) else "Damaged",floori(site.condition*100)]
		return state+", nobody to mend it" if need(i) and site.crew.is_empty() else state
	if i in plots.power.dark:
		return "No power"
	if need(i) and site.crew.is_empty():
		return "Nobody to work it: "+vacancy()
	if site.tier>=3:
		return "Short of hands: "+vacancy() if site.crew.size()<need(i) else ""
	var why: String = plots.improve_fault(i)
	if why:
		return why
	if not site.auto:
		return "Waiting for your order" if site.growth>=100 else ""
	if site.crew.size()<need(i):
		return "Short of hands: "+vacancy()
	return "Slow: the yard needs %s" % mood.want().to_lower() if need(i) and mood.level<GOOD else ""


func vacancy() -> String:
	if mood.needs.is_empty() or mood.needs.Beds[0]<=working().size():
		return "no free bed"
	return "nobody comes while the yard is unhappy" if mood.level<LOW else "someone is on the way"


# Caps to skip the rest of the wait. Materials are paid either way.
func rush_price(i: int) -> int:
	return ceili((100-plots.sites[i].growth)*.25*int(plots.sites[i].tier))


func rush(i: int) -> bool:
	var why: String = plots.improve_fault(i)
	var caps := rush_price(i)
	if not why and game.bag.count("caps")<caps:
		why = "Needs %d caps to rush" % caps
	if why:
		game.notify(why)
		return false
	if not plots.upgrade(i):
		return false
	game.bag.exchange({"caps":-caps})
	return true


# A raid held puts heart into everyone.
func held(i: int) -> bool:
	var site: Dictionary = plots.sites[i]
	if not site.building or site.tier>=3 or i in plots.harm.idle():
		return false
	if need(i)==0:
		site.growth = 100.0
	elif site.crew:
		site.growth = minf(100,site.growth+HELD[int(site.tier)])
	return ready(i) and plots.upgrade(i)


func ready(i: int) -> bool:
	return plots.sites[i].auto and plots.sites[i].growth>=100 and plots.improve_fault(i).is_empty()


# Once a second of play.
func tick() -> void:
	if not game.people or not game.people.is_inside_tree():
		return
	clock += 1
	if game.yard.defense.active:
		return
	fill()
	mood.measure()
	plots.harm.tick(self)
	for i in plots.sites.size():
		var site: Dictionary = plots.sites[i]
		if need(i)==0 or site.condition<1 or i in plots.power.dark or site.crew.is_empty():
			continue
		serve(i,int(site.tier))
		if site.tier<3:
			site.growth = minf(100,site.growth+100.0/SECONDS[int(site.tier)]*minf(1,share(i))*lerpf(.5,1.25,mood.level/100.0))
			if ready(i):
				plots.upgrade(i)
	welcome()
	life.direct()


# Work the player can stand and watch: the hurt are patched, the truck is panelled and the walls are mended.
func serve(i: int, tier: int) -> void:
	var car = game.car
	match plots.sites[i].building:
		"field_hospital":
			if game.hp>0 and game.hp<game.progress.max_hp() and game.player.position.distance_to(plots.place(i).origin)<9:
				game.hp = mini(game.progress.max_hp(),game.hp+tier)
				if clock-tended>30:
					game.notify("The Sisters are patching you up")
				tended = clock
		"war_rig_garage":
			if not car.driving and car.hp>0 and Vector2(car.position.x,car.position.z).length()<48:
				car.hp = mini(car.max_hull(),car.hp+tier)
		"repair_shop":
			if clock%20==0:
				for body in game.yard.placed.values():
					var full := int(game.yard.specs[body.get_meta("piece")].max_hp)
					body.set_meta("hp",mini(full,int(body.get_meta("hp"))+maxi(1,full*tier/100)))


# Word gets round about a yard with work, a spare bed and a decent mood.
func welcome() -> void:
	var open := range(plots.sites.size()).filter(func(i): return plots.sites[i].crew.size()<need(i))
	if open.is_empty() or mood.level<LOW or mood.needs.Beds[0]<=working().size():
		coming = 0
		return
	coming += 1.0 if mood.level>=GOOD else .5
	if coming<ARRIVAL:
		return
	coming = 0
	var best := ""
	for row in book.settlers:
		if not hired(row.id) and (best.is_empty() or fit(row.id,open[0])>fit(best,open[0])):
			best = row.id
	if best.is_empty():
		return
	put(best,open[0])
	game.people.refresh()
	var body: Person = game.people.here[best]
	body.position = Vector3(book.gate[0],0,book.gate[1])
	body.ground.call_deferred()
	game.notify("%s walked in looking for work" % person_name(best))


# Something here is being put up or put right.
func mending(i: int) -> bool:
	return plots.sites[i].condition<1 or clock-int(raised.get(i,-100))<30


func remark(id: String) -> String:
	var i := where(id)
	return book.jobs[plots.sites[i].building].says.pick_random() if i>=0 and plots.sites[i].building else ""
