extends SceneTree
const Intro = preload("res://first_watch/play/convoy_intro.gd")

func _initialize() -> void:
	var failed := 0
	var cases := [
		[Intro.next_phase("convoy_movie","finished")=="convoy_card","natural end enters title card"],
		[Intro.next_phase("convoy_movie","advance")=="convoy_card","explicit skip enters same card"],
		[Intro.next_phase("convoy_movie","pause")=="convoy_movie","pause cannot advance"],
		[Intro.next_phase("convoy_card","finished")=="convoy_card","duplicate finish cannot skip title card"],
		[Intro.next_phase("convoy_card","advance")=="treatment","continue enters unchanged treatment"],
		[Intro.next_phase("treatment","finished")=="treatment","late finish cannot repeat opening"],
		[Intro.next_phase("","finished")=="","continue path cannot enter cinematic"],
		[Intro.CARD=="You and six other survivors escaped into a sandstorm. Only your group reached the destination you were seeking.","exact title card"],
		[not FileAccess.file_exists(Intro.PATH) and Intro.refusal().contains("missing"),"public source contains no media or substitute"],
	]
	OS.set_environment("LONESTAR_CONVOY_INTRO","0")
	cases.append([not Intro.requested(),"default source-only launch stays ordinary"])
	OS.set_environment("LONESTAR_CONVOY_INTRO","1")
	cases.append([Intro.requested() and not Intro.refusal().is_empty(),"explicit intro request refuses missing approved media"])
	for row in cases:
		print("INTRO PASS " if row[0] else "INTRO FAIL ",row[1])
		failed += 0 if row[0] else 1
	print("INTRO_SOURCE_RESULT ",cases.size()-failed,"/",failed)
	quit(1 if failed else 0)
