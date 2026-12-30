extends RefCounted


func audit(speech, id: String, minimum: int) -> bool:
	var words := FileAccess.get_file_as_string(preload("res://content_path.gd").file("story/talk/%s.dialogue" % id))
	var rows: Dictionary = speech.tracks.get(id,{})
	var ok := rows.size()>=minimum
	for text in rows:
		var row: Array = speech.get_line(id,text)
		var take := load(speech.LIBRARY+row[0]) as AudioStream
		if not take or not words.contains(text):
			return false
		var error := absf(row[1].size()/speech.RATE-take.get_length())
		if error>.022 or row[1].max()<100 or row[1].min()!=0:
			print("CHECK take ",row[0]," duration ",take.get_length()," difference ",error)
			ok = false
	return ok


func test(testbed) -> void:
	var game = testbed.game
	var performance = game.conversation.performance
	if not testbed.check(performance!=null and performance.channels.size()==2,"dual voice and interruption channels"):
		return
	testbed.check(audit(performance,"ticket",78) and audit(performance,"dealer",6),
			"spoken text, decoded duration and mouth envelopes match the selected lines")
	var clerk: Node3D = game.people.find("ticket")
	var dealer: Node3D = game.people.find("dealer")
	var source: Vector3 = game.player.position
	var saved: String = JSON.stringify(game.saves.snapshot(),"",true,true)
	game.player.position = clerk.position*Vector3(1,0,1)+Vector3(.24,.003,1.82)
	await testbed.hold(2)
	game.player.look_at(Vector3(clerk.position.x,game.player.position.y,clerk.position.z))
	game.player.camera.look_at(clerk.position*Vector3(1,0,1)+Vector3.UP*1.59)
	await testbed.hold(2)
	testbed.check(game.aim(3.5)==clerk and game.interact(),"address Ticket at actual eye level")
	await testbed.hold(28)
	var phrase: String = performance.phrase
	var at: Vector3 = performance.channels[performance.index].global_position
	var jaw = clerk.get_node("VisualRoot").get_meta("expression",null)
	testbed.check(performance.active and performance.speaker=="Ticket" and phrase in game.modal and phrase.length()>20,
		"clerk plays the same phrase appearing on screen")
	testbed.check(at.distance_to(clerk.position)<1. and (not jaw or jaw.voice!=null),"face and nearby source share the active take")
	testbed.check(game.conversation.choose(1),"advance mid-word")
	await testbed.hold(7)
	testbed.check(performance.active and performance.phrase!=phrase and performance.phrase in game.modal,
		"new line replaces live performance")
	testbed.check(game.conversation.start("dealer",dealer),"switch straight to the Dealer")
	await testbed.hold(6)
	testbed.check(performance.actor==dealer and performance.speaker=="Dealer" and (not jaw or not jaw.voice),
		"voice follows the new speaker and leaves the first face at rest")
	game.ticket.close()
	await testbed.hold(6)
	testbed.check(not performance.active and performance.actor==null and performance.phrase=="","close interrupts voice")
	testbed.check(not performance.say(dealer,"Dealer","Edited dialogue."),"an edited line keeps its own words")
	testbed.check(game.saves.restore(saved),"rollback dialogue state")
	game.player.position = source
	await testbed.hold(27)
