extends RefCounted

const Company = preload("res://afterstorm/cast/company.gd")
const Articulation = preload("res://afterstorm/cast/articulation.gd")
const INDEX := "res://afterstorm/dialogue/index.json"


func run(suite, actor: Node3D) -> void:
	# The voice pack is optional for archive-only installations.
	if not FileAccess.file_exists(INDEX):
		return
	var tracks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	var matched := 0
	var count := 0
	var opening := ""
	var convoy := ""
	for speaker in tracks:
		for words in tracks[speaker]:
			var row: Array = tracks[speaker][words]
			count += 1
			if Articulation.new().bind(words,row[1].size(),50.):
				matched += 1
			if row[0]=="ticket_000.ogg":
				opening = words
			if row[0]=="ticket_002.ogg":
				convoy = words
	suite.expect(count>=84 and matched==count,"Every recording has exact word and timing coverage")
	if opening.is_empty() or convoy.is_empty():
		suite.expect(false,"Original opening and convoy recordings are present")
		return
	var length: int = tracks.ticket[opening][1].size()
	suite.expect(not Articulation.new().bind(opening+"!",length,50.) and
		not Articulation.new().bind(opening,length+1,50.) and
		not Articulation.new().bind(opening,length,60.),
		"Edited words, duration or sample rate drop the recorded mouth timing")
	var take := Articulation.new()
	if take.bind(opening,length,50.):
		var tongue := take.pose(1.46,1.)
		var stop := take.pose(5.26,1.)
		var vowel := take.pose(5.40,1.)
		var end := take.pose(5.49,1.)
		suite.expect(tongue.w>.8 and stop.x<.03 and vowel.x>.15 and vowel.z>.75 and end.x<.03,
			"Ticket articulates three, closes for b, rounds the vowel, closes for m")
	var levels := PackedFloat32Array(tracks.ticket[convoy][1])
	for i in levels.size():
		levels[i] /= 255.
	Company.dialogue(actor,true,convoy)
	Company.voice(actor,convoy,levels)
	var figure := actor.get_node("VisualRoot")
	var face = figure.get_meta("expression")
	var body: AnimationPlayer = figure.get_meta("motion")
	face.voice.age = 3.
	await suite.wait(20)
	suite.expect(face.diction and face.jaw.x<.04 and face.acting.glance.y<-.12 and
		face.acting.attitude.z<-.6 and body.speed_scale<.30,
		"During the convoy pause Ticket looks down and quiets his voice and hands")
	Company.stop_voice(actor)
	await suite.wait(10)
	suite.expect(not face.diction and face.acting.glance.length()<.01 and
		body.current_animation=="listen" and is_equal_approx(body.speed_scale,1.),
		"Interruption returns the hands to listening and releases mouth control")
