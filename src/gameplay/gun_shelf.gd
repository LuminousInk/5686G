class_name GunShelf
extends RefCounted

# Randy mends one gun at a time and hands it over when a wave has been held.
const EARNED := [0,1,2,4,6]


# The wave still owed for a gun, or 0 when it is yours. One in hand, loaded or modified by an older save stays yours.
static func owed(game, index: int) -> int:
	if index<0 or index>=EARNED.size() or game.yard.defense.completed>=EARNED[index]:
		return 0
	var arm = game.armory
	var id: String = arm.weapons[index].id
	return 0 if game.weapon.id==id or arm.clips[id]>0 or arm.upgrades[id] else EARNED[index]


static func news(game, wave: int) -> String:
	var index := EARNED.find(wave)
	return "   ·   Randy fixed the %s (%d)" % [game.armory.weapons[index].name,index+1] if index>0 else ""
