extends RefCounted

# Signing the manifest is the only source of the initial ration allotment.
# Restore uses Persistence and never repeats this transaction.
const STOCK := {"caps":15,"ammo":24,"metal_scrap":8,"wood_scrap":4,
	"water":ConvoyState.SIZE*3,"food":ConvoyState.SIZE*6}


static func sign_manifest(game, profile: Dictionary) -> bool:
	if game.convoy.active() or not ConvoyState.valid_profile(profile):
		return false
	var stock := InventoryState.new()
	stock.catalog = game.bag.catalog
	if not stock.exchange(STOCK) or profile.job >= game.armory.weapons.size():
		return false
	var job: Dictionary = ConvoyState.JOBS[profile.job]
	var origin: Dictionary = ConvoyState.ORIGINS[profile.origin]
	game.convoy.profile = profile.duplicate()
	game.progress.convoy = ConvoyState.bonuses(profile)
	stock.capacity = game.progress.bonus("capacity")
	game.bag = stock
	game.hp = game.progress.max_hp()
	game.ap = 100
	for id in game.armory.clips:
		game.armory.clips[id] = 0
	game.rounds = 0
	game.armory.equip(profile.job)
	game.rounds = game.armory.capacity()
	game.armory.clips[game.weapon.id] = game.rounds
	game.car.hp = game.car.max_hull()
	for mark in ["first_watch","was_"+job.was,"origin_"+origin.id,"met_vance","met_ticket"]:
		game.story.mark(mark)
	return true


static func night(game) -> void:
	game.director.acting = true
	var hours = game.director.hours
	hours.now.clear()
	hours._process(0)
	game.news.hush()
	game.ttl = 0


static func withdraw_dummy(game) -> void:
	if is_instance_valid(game.dummy):
		game.dummy.collision_layer = 0
		game.dummy.queue_free()
		game.targets.erase(game.dummy)
		game.dummy = null
