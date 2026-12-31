class_name GunShelf
extends RefCounted

# One gun at a time is mended and left on the workbench, by raids held. The story's raids count as much as the waves.
const EARNED := [0,1,2,3,5]
const STORY := ["raid_prologue","raid_640","raid_915","raid_410"]
const KEEP := "gun_shelf_owned_"


static func held(game) -> int:
	var many: int = game.yard.defense.completed
	if game.story:
		for id in STORY:
			if game.story.marks.has(id):
				many += 1
	return many


# Raids still to hold for a gun, or 0 when it is yours. One in hand, loaded or modified by an older save stays yours.
static func owed(game, index: int) -> int:
	if index<0 or index>=EARNED.size() or held(game)>=EARNED[index]:
		return 0
	var arm = game.armory
	var id: String = arm.weapons[index].id
	if game.story and game.story.marks.has(KEEP+id):
		return 0
	return 0 if game.weapon.id==id or arm.clips[id]>0 or arm.upgrades[id] else EARNED[index]-held(game)


# Only the shared player selection route enforces earning and remembers older-save ownership.
# Internal Armory.equip (including initialize/restore/test) retains its original authority.
static func select(game,index: int) -> bool:
	var arm = game.armory
	if index<0 or index>=arm.weapons.size():
		return false
	var convoy = game.get("convoy")
	if convoy is ConvoyState and convoy.first_night() and index!=convoy.profile.job:
		_feedback(game,game.weapon.name+" issued until dawn")
		return false
	var debt := owed(game,index)
	if debt>0:
		_feedback(game,"%s   ·   %d more %s" % [arm.weapons[index].name,debt,"raid" if debt==1 else "raids"])
		return false
	var prior: int = arm.weapons.find(game.weapon)
	# A repeated hotkey or inventory confirmation must not interrupt a live reload.
	if prior!=index and not arm.equip(index):
		return false
	if game.story:
		for which in [prior,index]:
			if which>=0 and which<EARNED.size() and held(game)<EARNED[which]:
				var id: String = arm.weapons[which].id
				game.story.mark(KEEP+id)
	# Hotkeys already have a receipt in PlayerInput. Inventory uses this one on close.
	if game.pad.tab==0:
		var status := "%d/%d loaded" % [game.rounds,arm.capacity()]
		if arm.view.reload_left>0:
			status = "Reloading"
		elif game.rounds==0:
			status = "Reload" if game.bag.count(game.weapon.ammo_id)>0 else "No reserve ammo"
		_feedback(game,"%s   ·   %s" % [game.weapon.name,status])
	return true


static func _feedback(game, text: String) -> void:
	if game.watch and game.convoy.first_night():
		game.watch.notice(text)
	else:
		game.notify(text)


# The next gun along that is yours, round to the first again; -1 means none other.
static func next(game) -> int:
	var convoy = game.get("convoy")
	if convoy is ConvoyState and convoy.first_night():
		return -1
	var many: int = game.armory.weapons.size()
	var at: int = game.armory.weapons.find(game.weapon)
	for step in range(1,many):
		if owed(game,(at+step)%many)==0:
			return (at+step)%many
	return -1


static func cycle(game, emit: Callable) -> void:
	var index := next(game)
	if index>=0:
		emit.call(KEY_1+index)


# Said only when a genuine progress transition crosses an earning threshold.
static func news(game,before: int,after: int) -> String:
	var ready: Array[String] = []
	for index in range(1,mini(EARNED.size(),game.armory.weapons.size())):
		if before<EARNED[index] and EARNED[index]<=after:
			ready.append("%s (%d)" % [game.armory.weapons[index].name,index+1])
	if ready.is_empty():
		return ""
	var credit: String = "Randy fixed: " if game.story and game.story.has("randy_online") else "Weapons available: "
	return "   ·   "+credit+", ".join(ready)


# Defense increments counted waves before the ordinary receipt and front supplies receipt.
static func wave_news(game,counted: bool) -> String:
	var after := held(game)
	return news(game,after-int(counted),after)


# Keep Director's single genuine mark authority. Counted endless already incremented Defense.
static func story_news(game,id: String) -> String:
	var before := held(game)
	if id=="raid_endless" and game.yard.defense.counted:
		before -= 1
	game.story.mark(id)
	return news(game,before,held(game))
