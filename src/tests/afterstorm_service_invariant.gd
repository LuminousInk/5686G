extends SceneTree
# Focused controller invariant on a disposable actual yard fixture.
# Synthetic time/signal inputs here are NOT the ordinary gameplay proof.
# The separate normal-input Day2 witness uses real E and an unforced clock.
var passed:=0
var failed:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,label:String)->void:
	print("AFTERSTORM_SERVICE_INVARIANT ","PASS " if ok else "FAIL ",label)
	if ok:passed+=1
	else:failed+=1

func run()->void:
	var scene:=load("res://main.tscn") as PackedScene
	if not scene:quit(2);return
	var zone:=scene.instantiate()
	root.add_child(zone)
	for i in 15:await physics_frame
	var game=zone.get_node_or_null("Game")
	if not is_instance_valid(game) or not is_instance_valid(game.storm):quit(2);return
	var storm:Weather=game.storm
	game.director.acting=true # Fixture only: exercise the real authored controller queue.
	check(storm.phase==Weather.Phase.CALM and not game.story.has(Weather.MARK) and not game.story.at("act1_timetable","waybill") and storm.free_moment(),"actual initial current yard fixture is calm and not at Waybill")
	var started:=storm.begin_service()
	check(started and storm.service_only and not storm.raiders and storm.phase==Weather.Phase.FAR and storm.owed<0.,"standalone begins the sole real Weather without raiders")
	if not started:quit(2);return
	storm.seek(0.)
	check(storm.phase==Weather.Phase.INSIDE and not game.story.has(Weather.MARK) and is_instance_valid(storm.land),"standalone inside makes actual dust but never consumes authored mark")
	storm.story_moved("act1_timetable","waybill") # Focused signal fixture, not a playthrough.
	check(is_equal_approx(storm.owed,25.) and storm.service_only,"actual Waybill signal queues an independent authored front while standalone is active")
	storm.roll(30.)
	check(is_equal_approx(storm.owed,25.) and storm.service_only and not storm.begin_service(),"owed countdown waits while standalone is active; no second front")
	storm.seek(Weather.HOLD+Weather.CLEAR+Weather.WASH+1.)
	check(storm.phase==Weather.Phase.CALM and not storm.service_only and is_equal_approx(storm.owed,25.) and not game.story.has(Weather.MARK),"standalone settles without mark and retains exact owed authored front")
	check(not storm.begin_service(),"standalone cannot replace an already owed authored front")
	storm.roll(30.)
	check(storm.phase==Weather.Phase.FAR and not storm.service_only and storm.raiders and storm.owed<0.,"normal owed front starts with original raider authority after calm")
	storm.seek(0.)
	check(game.story.has(Weather.MARK) and not storm.service_only,"actual authored inside still writes its own mark")
	storm.settle(false)
	for i in 2:await process_frame
	zone.queue_free()
	for i in 2:await process_frame
	print("AFTERSTORM_SERVICE_INVARIANT_RESULT ",passed,"/",failed," fixture_only=true")
	quit(0 if failed==0 else 2)
