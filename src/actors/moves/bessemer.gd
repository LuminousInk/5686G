extends "res://actors/moves/conductor.gd"

# Bessemer, who keeps the Overlord's fires. A furnace on his back, a maul with a hot end, and opinions about both.
# He pours: fans of slag you walk between. Then he has to open the damper, and that is when to hurt him.


func begin() -> void:
	super()
	weight = 3.0
	count = 4
	gap = 22
	pace = .8
	help = [[{"enemy_id":"sprue","count":3}],[{"enemy_id":"doorman","count":1},{"enemy_id":"hound","count":2}]]


func muzzle() -> Vector3:
	return body.position+body.basis*Vector3(-.5,1.9,-1.3)


func slug() -> void:
	var from := muzzle()
	var at: Vector3 = brain.eyes.spot()+Vector3.UP*.95
	var way := at-from
	var odd := burst%2
	brain.show_clip("attack2" if odd else "attack",true,1.5)
	sound("blast",1.3,-4)
	for i in 5+odd:
		var turned := way.rotated(Vector3.UP,(i-(4+odd)*.5)*.17)
		Slugs.of(game).fire(brain,from,from+turned,11.5,int(brain.spec.game_damage),Color("ff6a1c"),2.2)
	since_shot = 0


func advance() -> void:
	brain.face(brain.eyes.spot(),.04)


func cool() -> int:
	return 150 if not brain.rage else 100
