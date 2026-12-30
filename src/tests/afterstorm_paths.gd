extends RefCounted

# A resident crossed the east turret during an assault. In a real reload that
# moved the planted gun half a metre and silently changed its wire endpoints.
func test(testbed) -> void:
	var game = testbed.game
	var yard = game.yard
	var worker: Person = game.people.find("pilar")
	if not testbed.check(worker!=null and yard.placed.is_empty(),"east lane starts with Pilar and no buildings"):
		return
	var site := Vector3(14,0,2)
	var base := worker.global_position
	var old: Vector3 = game.player.position
	game.player.position = Vector3(-3,.01,11)
	worker.walking = false
	worker.wait = 60.
	worker.global_position = site+Vector3(.357,0,.359)
	await testbed.hold(2)
	var rows := [{"building_id":"auto_turret","hp":120,"x":14.,"y":0.,"z":2.,"turn":0.}]
	testbed.check(not yard.obstruction("auto_turret",site,0).is_empty(),"live placement protects residents")
	testbed.check(yard.uses.fit(rows)==[site],"a passing worker cannot move a saved turret")
	yard.construct("auto_turret",site,120)
	await testbed.hold(1)
	yard.paths.resume()
	testbed.check(worker.position.distance_to(site)>.7 and yard.placed.has(site),"resident yields to restored structure")
	worker.position = site+Vector3.BACK*2.8
	var goal := site+Vector3.FORWARD*2.8
	worker.go(goal)
	var gap := INF
	for i in 422:
		await testbed.hold(1)
		var rel := (worker.position-site).abs()
		gap = minf(gap,Vector2(maxf(rel.x-.48,0.),maxf(rel.z-.39,0.)).length())
		if not worker.walking:
			break
	print("WALK clearance ",gap," m finish ",worker.position)
	testbed.check(gap>.29 and worker.position.distance_to(goal)<.14,"resident walks around the turret without crossing its footprint")
	yard.remove_piece(site)
	worker.position = base
	worker.plan = -1
	worker.wait = 5.
	worker.walking = false
	worker.settle()
	game.player.position = old
	await testbed.hold(3)
