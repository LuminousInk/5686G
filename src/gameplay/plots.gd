class_name Plots
extends Node3D

# Yard plots. Clear one, choose what it is for, and it raises and improves itself after each raid held.
signal struck(site_index: int)
signal mended(site_index: int)
const RISE := 2.6
var game
var plan: Dictionary
var catalog := {}
var sites := []
var bodies := []
var guards := PlotGuards.new()
var desk := PlotDesk.new(self)
var power := PlotPower.new(self)
var crew: PlotCrew
var harm := PlotHarm.new(self)
var pulse := 0


func _init(session) -> void:
	game = session
	name = "Plots"
	plan = preload("res://gameplay/yard_layout_legacy.gd").select(game.data("buildings/plots"),YardMoves.ready())
	assert(not plan.is_empty(),"Yard layout selection failed")
	for spec in plan.buildings:
		catalog[spec.id] = spec
	for plot in plan.plots:
		sites.append(blank(plot))
		bodies.append(null)
	YardMoves.apply(game,plan)
	crew = PlotCrew.new(self)
	if plan.get("yard_layout")=="claude_long":
		YardTrack.lay(self,plan.yard.tracks,game.get_parent().get_node("Sidings/Mesh").mesh,game.get_parent().lighting.hybrid,preload("res://private_preview/optional_rail_visuals.gd").from_zone(game.get_parent()))


func _ready() -> void:
	guards.game = game
	add_child(guards)
	for i in sites.size():
		show_site(i)


# The outer wall goes up on open ground, so there is nothing to clear first.
static func blank(plot: Dictionary) -> Dictionary:
	return {"clear":plot.size=="wall","building":"","tier":0,"auto":true,"crew":[],"growth":0.0,"condition":1.0}


func level(i: int) -> Dictionary:
	return catalog[sites[i].building].tiers[int(sites[i].tier)-1]


# A struck building keeps its tier but stops working once wrecked. struck and mended say when it changes.
func strike(site_index: int, damage: int) -> void:
	harm.strike(site_index,damage)


# 1 is whole, 0 is a wreck.
func condition(site_index: int) -> float:
	return sites[site_index].condition


# What a plot is doing now: nothing when it is empty, wrecked or has no power.
func tier(i: int) -> Dictionary:
	return level(i) if sites[i].building and i not in power.dark and not harm.wrecked(i) else {}


func standing() -> bool:
	return sites.any(func(site): return site.building!="")


func options(i: int) -> Array:
	return plan.buildings.filter(func(spec): return spec.size==plan.plots[i].size)


# Why this building cannot be raised here, or nothing.
func fault(i: int, id: String) -> String:
	if game.yard.defense.active:
		return "Not during a raid"
	if not sites[i].clear:
		return "Clear the site first"
	if sites[i].building:
		return "Something stands here already"
	var spec: Dictionary = catalog[id]
	if spec.size!=plan.plots[i].size:
		return "Wrong size for this plot"
	for site in sites:
		if not site.building:
			continue
		var other: Dictionary = catalog[site.building]
		if other.id==id and spec.size in ["large","major"]:
			return "Already in the yard"
		if plan.factions[spec.faction].rival==other.faction or plan.factions[other.faction].rival==spec.faction:
			return "%s will not work beside the %s" % [plan.factions[spec.faction].name,plan.factions[other.faction].name]
	var short := power.fault(i,spec,1)
	if short:
		return short
	if occupied(i):
		return "Hand-built pieces are in the way"
	return PlotPage.missing(game,spec.tiers[0].cost)


func occupied(i: int) -> bool:
	for area in areas(i):
		var half: Vector3 = area[1]*.5
		for point in game.yard.placed:
			var local: Vector3 = area[0].affine_inverse()*point
			if absf(local.x)<half.x+.8 and absf(local.z)<half.z+.8:
				return true
	return false


# Ground a plot takes up, as frames and sizes. A wall can turn a corner.
func areas(i: int) -> Array:
	var plot: Dictionary = plan.plots[i]
	if plot.size!="wall":
		return [[place(i),PlotBuild.size_of(plot)]]
	var frames := PlotWall.frames(plot)
	return range(frames.size()).map(func(k): return [frames[k],Vector3(PlotWall.span(plot),0,2.4)])


func place(i: int) -> Transform3D:
	var plot: Dictionary = plan.plots[i]
	return Transform3D(Basis(Vector3.UP,deg_to_rad(plot.yaw)),Vector3(plot.position[0],0,plot.position[1]))


static func price(level: Dictionary) -> Dictionary:
	return InventoryState.payment(level.cost)


func clear_site(i: int) -> bool:
	if sites[i].clear:
		return false
	if game.yard.defense.active:
		game.notify("Not during a raid")
		return false
	if power.locked(i):
		game.notify("This plot opens at %d power" % plan.plots[i].needs)
		return false
	if occupied(i):
		game.notify("Hand-built pieces are in the way")
		return false
	sites[i].clear = true
	var gain := {}
	for id in plan.clear_yield:
		gain[id] = mini(int(plan.clear_yield[id]),game.bag.limit(id)-game.bag.count(id))
	var accepted: bool = game.bag.exchange(gain)
	show_site(i)
	dust(i)
	# A full pack can still clear a site; only real recovered stock gets the pickup cue.
	if accepted and game.watch and game.convoy.active() and gain.values().any(func(amount): return amount>0):
		game.watch.cue("salvage")
	game.notify("Site clear   ·   +%d Metal   +%d Wood" % [gain.metal_scrap,gain.wood_scrap])
	return true


func build(i: int, id: String) -> bool:
	var why := fault(i,id)
	if why:
		game.notify(why)
		return false
	var work_site: Vector3 = to_global(place(i).origin)
	var paid: bool = game.bag.exchange(price(catalog[id].tiers[0]))
	sites[i].building = id
	sites[i].tier = 1
	settle(i,1)
	if paid and game.watch and game.convoy.active():
		game.watch.cue("build",work_site)
	game.notify(catalog[id].name+" going up")
	return true


func improve_fault(i: int) -> String:
	if not sites[i].building or sites[i].tier>=3:
		return "Nothing to improve"
	if game.yard.defense.active:
		return "Not during a raid"
	if sites[i].condition<1:
		return "Damaged: mend it first"
	var spec: Dictionary = catalog[sites[i].building]
	var short := power.fault(i,spec,int(sites[i].tier)+1)
	return short if short else PlotPage.missing(game,spec.tiers[int(sites[i].tier)].cost)


func upgrade(i: int) -> bool:
	if improve_fault(i):
		return false
	if not game.bag.exchange(price(catalog[sites[i].building].tiers[int(sites[i].tier)])):
		return false
	sites[i].tier += 1
	sites[i].growth = 0.0
	settle(i,int(sites[i].tier))
	game.notify("%s   ·   %s" % [catalog[sites[i].building].name,level(i).name])
	return true


func demolish(i: int) -> bool:
	if not sites[i].building or game.yard.defense.active:
		return false
	var less := int(level(i).bonus.get("capacity",0))
	for id in InventoryState.RESOURCES:
		if game.bag.count(id)>game.bag.limit(id)-less:
			game.notify("Carrying too much %s to lose this store" % PadPages.label(id))
			return false
	var back := harm.scrap(i)
	# The crew wait here for whatever goes up next.
	sites[i].merge({"building":"","tier":0,"growth":0.0,"condition":1.0},true)
	settle(i,0)
	for id in back:
		back[id] = mini(back[id],game.bag.limit(id)-game.bag.count(id))
	game.bag.exchange(back)
	dust(i)
	return true


# Everything that follows from a changed plot.
func settle(i: int, fresh: int) -> void:
	if fresh:
		crew.raised[i] = crew.clock
	show_site(i,fresh)
	refit()
	crew.fill()
	crew.mood.measure()


func refit() -> void:
	power.settle()
	apply()
	guards.post(self)
	game.yard.defense.changed = true


func apply() -> void:
	game.progress.extra = sums(sites,harm.idle())
	game.bag.capacity = game.progress.bonus("capacity")
	game.hp = mini(game.hp,game.progress.max_hp())
	game.car.hp = mini(game.car.hp,game.car.max_hull())


# Shelves still hold without power; everything else stops.
func sums(rows: Array, off := []) -> Dictionary:
	var total := {}
	for i in rows.size():
		var site: Dictionary = rows[i]
		if site.building:
			var bonus: Dictionary = catalog[site.building].tiers[int(site.tier)-1].bonus
			for effect in bonus:
				if i in off and effect!="capacity":
					continue
				total[effect] = total.get(effect,0)+int(bonus[effect])
	return total


func dust(i: int) -> void:
	if bodies[i]:
		game.yard.feel.puff(bodies[i],Vector3.ZERO,PlotBuild.size_of(plan.plots[i]))


func show_site(i: int, fresh := 0) -> void:
	if is_instance_valid(bodies[i]):
		bodies[i].free()
	var body := StaticBody3D.new()
	body.name = "Plot%d" % (i+1)
	body.transform = place(i)
	body.set_meta("plot",i)
	bodies[i] = body
	add_child(body)
	PlotGround.lay(body,plan.plots[i],sites[i],i,game.watch!=null and plan.plots[i].size=="major")
	if not sites[i].building:
		return
	var spec: Dictionary = catalog[sites[i].building]
	var faction: Dictionary = plan.factions[spec.faction]
	var wall: bool = spec.size=="wall"
	var parts := PlotWall.raise(body,plan.plots[i],int(sites[i].tier)) if wall else PlotBuild.raise(body,spec,faction,int(sites[i].tier))
	if not wall:
		PlotBuild.fly(body,spec.faction,faction,PlotBuild.size_of(plan.plots[i]),int(sites[i].tier))
	if fresh:
		PlotBuild.going_up(body,parts,fresh,RISE)
		dust(i)


func snapshot() -> Array:
	return sites.map(PlotRows.pack) if range(sites.size()).any(func(i): return sites[i]!=blank(plan.plots[i])) else []


# Rows have passed valid(), which also names their fields.
func restore(rows: Array) -> void:
	desk.screen = ""
	for i in sites.size():
		sites[i] = rows[i] if rows else blank(plan.plots[i])
		show_site(i)
	crew.life.snap = true
	refit()


func _physics_process(_delta: float) -> void:
	pulse += 1
	# Hand-built generators come and go without telling the plots.
	if pulse%20==0 and power.settle():
		apply()
		guards.post(self)
	if pulse%60==0:
		crew.tick()
	if game.yard.defense.active:
		guards.fight(game.yard.defense.attackers)
