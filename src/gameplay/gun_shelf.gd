class_name GunShelf
extends RefCounted

const EARNED := {"ember":0,"rattler":1,"sundog":2,"arcwell":4,"zenith":6}
const ACT_RAIDS := ["raid_prologue","raid_640","raid_915","raid_410","raid_after"]
const KEEP := "gun_shelf_owned_"


static func progress(game) -> int:
	var total := int(game.yard.defense.completed)
	for label in ACT_RAIDS:
		if game.story.marks.has(label):
			total += 1
	return total


static func owed(game, index: int) -> int:
	var arm = game.armory
	if index<0 or index>=arm.weapons.size():
		return 0
	var id: String = arm.weapons[index].id
	var goal := int(EARNED.get(id,0))
	if progress(game)>=goal or game.story.marks.has(KEEP+id):
		return 0
	# Older-save exception: a held, loaded or modified item remains owned.
	return 0 if game.weapon.id==id or int(arm.clips.get(id,0))>0 or not arm.upgrades.get(id,[]).is_empty() else goal


static func select(game,index: int) -> bool:
	var arm = game.armory
	if index<0 or index>=arm.weapons.size():
		return false
	var debt := owed(game,index)
	if debt>0:
		game.notify("%s   ·   Hold wave %d" % [arm.weapons[index].name,debt])
		return false
	var prior: String = game.weapon.id
	if not arm.equip(index):
		return false
	# Keep explicitly owned older-save items after an empty one is put away.
	# Story marks already persist; no additional save fields or payments.
	for id in [prior,game.weapon.id]:
		if progress(game)<int(EARNED.get(id,0)) and not game.story.marks.has(KEEP+id):
			game.story.mark(KEEP+id)
	return true


static func next_index(game) -> int:
	var choices: Array = game.armory.weapons
	var current := choices.find(game.weapon)
	for offset in range(1,choices.size()):
		var index := posmod(current+offset,choices.size())
		if owed(game,index)==0:
			return index
	return -1


static func news(game,before: int,after: int) -> String:
	var parts: Array[String] = []
	for index in game.armory.weapons.size():
		var spec: Dictionary = game.armory.weapons[index]
		var unlock := int(EARNED.get(spec.id,0))
		if unlock>0 and before<unlock and unlock<=after:
			parts.append("%s (%d)" % [spec.name,index+1])
	if parts.is_empty():
		return ""
	return ("Randy fixed: " if game.story.has("randy_online") else "Weapons available: ")+", ".join(parts)


# Input route retains its original synthetic key and cancellation behavior.
static func cycle(game, emit: Callable) -> void:
	var index := next_index(game)
	if index>=0:
		emit.call(KEY_1+index)


static func append_text(message: String, unlock: String) -> String:
	return message+("   ·   "+unlock if not unlock.is_empty() else "")


# Defense increments counted waves before either ordinary receipt.
static func wave_receipt(game, message: String, counted: bool) -> String:
	var after := progress(game)
	return append_text(message,news(game,after-int(counted),after))


# Director is the only authority for the existing genuine story raid mark.
# A counted endless raid has already incremented Defense.completed.
static func finish_story_raid(game,id: String) -> String:
	var before := progress(game)
	if id=="raid_endless" and game.yard.defense.counted:
		before -= 1
	game.story.mark(id)
	return news(game,before,progress(game))
