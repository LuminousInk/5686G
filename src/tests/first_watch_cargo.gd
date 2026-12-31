extends "res://tests/first_watch_checkpoint.gd"

# Run twice with the same fresh XDG_DATA_HOME and First Watch fixture flags.
# The second process may resume only the exact autosave from the first.
const RECEIPT := "user://first-watch-cargo.test"


func delivered(n: int) -> bool:
	var state: ConvoyState = game.convoy
	# Nettie brings 12 food, 7 water and 2 wood. Truck plus Abundance add
	# four of each provision, then seven survivors eat and drink.
	return (state.day==1+n and state.route=="nettie" and state.fixed==["truck"] and state.fuel==1
		and state.profile.job==1 and state.profile.aim==2 and state.profile.deputy=="pilar"
		and game.car.hp==205 and game.weapon.id=="rattler" and game.bag.count("rubber")==1
		and game.bag.count("metal_scrap")==0 and game.bag.count("food")==42+n*9
		and game.bag.count("water")==21+n*4 and game.bag.count("wood_scrap")==4+n*2)


func start_run() -> bool:
	if not await launch("new") or not await register({1:"job1",2:"aim2",3:"pilar"}):
		return false
	for id in ["tires","barrel","truck"]:
		if not await interact(id):
			return false
	if "fix" not in watch.note.actions:
		return false
	await key(KEY_1)
	if not await choose_lead("nettie") or not delivered(0) or not watch.overlay.fault.is_empty():
		return false
	var digest := FileAccess.get_sha256(SLOT)
	var receipt := FileAccess.open(RECEIPT,FileAccess.WRITE)
	return not digest.is_empty() and receipt!=null and receipt.store_string(digest)


func dawn(n: int) -> bool:
	if not await interact("fire") or "sleep" not in watch.note.actions:
		return false
	await key(KEY_1)
	await key(KEY_2)
	return delivered(n) and watch.overlay.fault.is_empty()


func run() -> void:
	var resume := FileAccess.file_exists(RECEIPT)
	if (not isolated() or resume!=FileAccess.file_exists(SLOT)
		or (resume and FileAccess.get_file_as_string(RECEIPT)!=FileAccess.get_sha256(SLOT))):
		print("CARGO REFUSED use a fresh isolated profile or the unchanged fixture from run one")
		quit(2)
		return
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	if not resume:
		check(await start_run(),"Outrider, Abundance and Pilar, first-night truck repair and Nettie’s route")
	elif check(await launch("continue"),"Continue from a fresh process"):
		check(delivered(0) and FileAccess.get_file_as_string(RECEIPT)==FileAccess.get_sha256(SLOT),
			"startup preserved original bytes, profile, truck and stock")
		check(await dawn(1),"first net delivery pays once")
		check(await resume_title() and delivered(1),"Continue preserves the first paid dawn")
		check(await dawn(2),"second day pays the repaired truck and Abundance bonuses once")
	print("CARGO RESULT failed=",failed)
	quit(1 if failed else 0)
