class_name Plots
extends Node3D

# Yard plots. Clear one, choose what it is for, and it raises and improves itself after each raid held.
const RISE := 2.6
var game
var plan: Dictionary
var catalog := {}
var sites := []
var bodies := []
var guards := PlotGuards.new()
var desk := PlotDesk.new(self)


func _init(session) -> void:
	game = session
	name = "Plots"
	plan = game.data("buildings/plots")
	for spec in plan.buildings:
		catalog[spec.id] = spec
	for plot in plan.plots:
		sites.append(blank())
		bodies.append(null)
	YardMoves.apply(game,plan)


func _ready() -> void:
	guards.game = game
	add_child(guards)
	for i in sites.size():
		show_site(i)


static func blank() -> Dictionary:
	return {"clear":false,"building":"","tier":0,"auto":true}


func tier(i: int) -> Dictionary:
	return catalog[sites[i].building].tiers[int(sites[i].tier)-1] if sites[i].building else {}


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
		if other.id==id and spec.size=="large":
			return "Already in the yard"
		if plan.factions[spec.faction].rival==other.faction or plan.factions[other.faction].rival==spec.faction:
			return "%s will not work beside the %s" % [plan.factions[spec.faction].name,plan.factions[other.faction].name]
	if occupied(i):
		return "Hand-built pieces are in the way"
	if not game.bag.accepts(price(spec.tiers[0])):
		return "Not enough materials"
	return ""


func occupied(i: int) -> bool:
	var half := PlotBuild.size_of(plan.plots[i])*.5
	for point in game.yard.placed:
		var local: Vector3 = place(i).affine_inverse()*point
		if absf(local.x)<half.x+.8 and absf(local.z)<half.z+.8:
			return true
	return false


func place(i: int) -> Transform3D:
	var plot: Dictionary = plan.plots[i]
	return Transform3D(Basis(Vector3.UP,deg_to_rad(plot.yaw)),Vector3(plot.position[0],0,plot.position[1]))


static func price(level: Dictionary) -> Dictionary:
	return InventoryState.payment(level.cost)


func clear_site(i: int) -> bool:
	if sites[i].clear or game.yard.defense.active:
		return false
	if occupied(i):
		game.notify("Hand-built pieces are in the way")
		return false
	sites[i].clear = true
	var gain := {}
	for id in plan.clear_yield:
		gain[id] = mini(int(plan.clear_yield[id]),game.bag.limit(id)-game.bag.count(id))
	game.bag.exchange(gain)
	show_site(i)
	dust(i)
	game.notify("Site clear   ·   +%d Metal   +%d Wood" % [gain.metal_scrap,gain.wood_scrap])
	return true


func build(i: int, id: String) -> bool:
	var why := fault(i,id)
	if why:
		game.notify(why)
		return false
	game.bag.exchange(price(catalog[id].tiers[0]))
	sites[i].building = id
	sites[i].tier = 1
	settle(i,1)
	game.notify(catalog[id].name+" going up")
	return true


func upgrade(i: int) -> bool:
	if not sites[i].building or sites[i].tier>=3 or game.yard.defense.active:
		return false
	if not game.bag.exchange(price(catalog[sites[i].building].tiers[int(sites[i].tier)])):
		return false
	sites[i].tier += 1
	settle(i,int(sites[i].tier))
	game.notify("%s   ·   %s" % [catalog[sites[i].building].name,tier(i).name])
	return true


func demolish(i: int) -> bool:
	if not sites[i].building or game.yard.defense.active:
		return false
	var spec: Dictionary = catalog[sites[i].building]
	var less := int(tier(i).bonus.get("capacity",0))
	for id in InventoryState.RESOURCES:
		if game.bag.count(id)>game.bag.limit(id)-less:
			game.notify("Carrying too much %s to lose this store" % PadPages.label(id))
			return false
	var back := {}
	for level in int(sites[i].tier):
		for id in spec.tiers[level].cost:
			back[id] = back.get(id,0)+int(spec.tiers[level].cost[id]*plan.refund)
	sites[i].building = ""
	sites[i].tier = 0
	settle(i,0)
	for id in back:
		back[id] = mini(back[id],game.bag.limit(id)-game.bag.count(id))
	game.bag.exchange(back)
	dust(i)
	return true


# Everything that follows from a changed plot.
func settle(i: int, fresh: int) -> void:
	apply()
	show_site(i,fresh)
	guards.post(self)
	game.yard.defense.changed = true


func apply() -> void:
	game.progress.extra = sums(sites)
	game.bag.capacity = game.progress.bonus("capacity")
	game.hp = mini(game.hp,game.progress.max_hp())
	game.car.hp = mini(game.car.hp,game.car.max_hull())


func sums(rows: Array) -> Dictionary:
	var total := {}
	for site in rows:
		if site.building:
			var bonus: Dictionary = catalog[site.building].tiers[int(site.tier)-1].bonus
			for effect in bonus:
				total[effect] = total.get(effect,0)+int(bonus[effect])
	return total


# A raid has been held: stores fill, the hurt are seen to, and plots improve themselves.
func harvest() -> void:
	guards.dismiss()
	var gain := {}
	var mend := 0
	for i in sites.size():
		var level := tier(i)
		if level.is_empty():
			continue
		for id in level.yields:
			gain[id] = gain.get(id,0)+int(level.yields[id])
		game.hp = mini(game.progress.max_hp(),game.hp+int(level.heal))
		mend = maxi(mend,int(level.mend))
	for id in gain:
		gain[id] = mini(gain[id],game.bag.limit(id)-game.bag.count(id))
	game.bag.exchange(gain)
	if mend:
		for body in game.yard.placed.values():
			var full: int = game.yard.specs[body.get_meta("piece")].max_hp
			body.set_meta("hp",mini(full,int(body.get_meta("hp"))+full*mend/100))
	var risen := PackedStringArray()
	for i in sites.size():
		if sites[i].building and sites[i].auto and upgrade(i):
			risen.append(catalog[sites[i].building].name)
	var words := PackedStringArray()
	for id in gain:
		if gain[id]>0:
			words.append("+%d %s" % [gain[id],PadPages.label(id).trim_suffix(" Scrap")])
	if risen:
		words.append(", ".join(risen)+" improved")
	if words:
		game.notify("   ".join(words))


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
	PlotGround.lay(body,plan.plots[i],sites[i],i)
	if not sites[i].building:
		return
	var spec: Dictionary = catalog[sites[i].building]
	var faction: Dictionary = plan.factions[spec.faction]
	var parts := PlotBuild.raise(body,spec,faction,int(sites[i].tier))
	PlotBuild.fly(body,spec.faction,faction,PlotBuild.size_of(plan.plots[i]),int(sites[i].tier))
	if fresh:
		var news := parts.filter(func(part): return int(part.get_meta("tier",fresh))==fresh)
		for n in news.size():
			var part: Node3D = news[n]
			var rest: Vector3 = part.position
			part.position = rest+Vector3.UP*1.4
			part.hide()
			var fall := part.create_tween()
			fall.tween_interval(RISE*n/maxi(1,news.size()))
			fall.tween_callback(part.show)
			fall.tween_property(part,"position",rest,.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		dust(i)


func snapshot() -> Array:
	return sites.map(func(site): return [int(site.clear),site.building,int(site.tier),int(site.auto)]) if sites.any(func(site): return site.clear) else []


# Rows have passed valid(), which also names their fields.
func restore(rows: Array) -> void:
	desk.screen = ""
	for i in sites.size():
		sites[i] = rows[i] if rows else blank()
		show_site(i)
	guards.post(self)
	game.yard.defense.changed = true


func _physics_process(_delta: float) -> void:
	if game.yard.defense.active:
		guards.fight(game.yard.defense.attackers)
