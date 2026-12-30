class_name GunShelf
extends RefCounted

# One gun at a time is mended and left on the workbench, by raids held. The story's raids count as much as the waves.
const EARNED := [0,1,2,3,5]
const STORY := ["raid_prologue","raid_640","raid_915","raid_410"]


static func held(game) -> int:
	var many: int = game.yard.defense.completed
	if game.story:
		many += STORY.filter(game.story.has).size()
	return many


# Raids still to hold for a gun, or 0 when it is yours. One in hand, loaded or modified by an older save stays yours.
static func owed(game, index: int) -> int:
	if index<0 or index>=EARNED.size() or held(game)>=EARNED[index]:
		return 0
	var arm = game.armory
	var id: String = arm.weapons[index].id
	return 0 if game.weapon.id==id or arm.clips[id]>0 or arm.upgrades[id] else EARNED[index]-held(game)


# The next gun along that is yours, round to the first again.
static func next(game) -> int:
	var many: int = game.armory.weapons.size()
	var at: int = game.armory.weapons.find(game.weapon)
	for step in range(1,many):
		if owed(game,(at+step)%many)==0:
			return (at+step)%many
	return at


# Said once, when the raid that earned it is over.
static func news(game) -> String:
	var index := EARNED.find(held(game))
	return "   ·   %s ready (%d)" % [game.armory.weapons[index].name,index+1] if index>0 else ""
