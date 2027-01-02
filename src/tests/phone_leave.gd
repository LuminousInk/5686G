extends SceneTree
# Android closes games it has put in the background without another word. What does a player get back?
# XDG_DATA_HOME=$(mktemp -d) LONESTAR_FIRST_WATCH=0 LONESTAR_FRONT=1 LONESTAR_TOUCH=1 godot --headless --path src --fixed-fps 60 -s res://tests/phone_leave.gd
const Talk = preload("res://tests/talker.gd")
var game
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print("PASS " if ok else "FAIL ",label)


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func leave_app() -> void:
	# A phone always brings the game back before it can put it away again.
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)


func caps_on_disk() -> int:
	var doc = JSON.parse_string(FileAccess.get_file_as_string(game.saves.slot))
	if doc is Dictionary:
		for row in doc.player.inventory:
			if row.item_id=="caps":
				return int(row.quantity)
	return -1


# Earn something, leave, and see whether the disk knows about it.
func keeps(label: String, expected: bool) -> void:
	game.bag.exchange({"caps":3})
	var now: int = game.bag.count("caps")
	leave_app()
	check((caps_on_disk()==now)==expected,label+" (%d in hand, %d on disk)" % [now,caps_on_disk()])


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	await wait(30)
	if FileAccess.file_exists(game.saves.slot):
		print("Use a fresh isolated profile")
		quit(2)
		return
	check(game.front!=null and game.front.thumbs!=null,"touch play")

	var older := FileAccess.open(game.saves.slot,FileAccess.WRITE)
	older.store_string("an older game")
	older.close()
	leave_app()
	check(FileAccess.get_file_as_string(game.saves.slot)=="an older game","leaving from the title touches nothing")
	game.front.show_state("")
	paused = false
	await wait(30)
	leave_app()
	check(FileAccess.get_file_as_string(game.saves.slot)=="an older game","a new game that has not saved yet never writes over an older one")
	paused = false

	check(game.saves.save_game(),"first save of this game")
	await keeps("walking about",true)
	check(paused,"the game waits while the phone is elsewhere")
	await keeps("with the menu already open",true)
	game.player.set_paused(false)
	await wait(5)

	var raider = game.spawn_enemy("raider",game.player.position+Vector3(0,0,-9))
	await wait(2)
	await keeps("with somebody hunting the player",false)
	game.player.set_paused(false)
	game.targets.erase(raider)
	raider.queue_free()
	await wait(5)

	var hp: int = game.hp
	game.hp = 0
	await keeps("dead",false)
	game.hp = hp
	game.player.set_paused(false)
	await wait(5)

	var body: Node3D = game.people.find("ticket")
	if body and game.reach.talk(body):
		await wait(5)
		check(game.conversation.active,"talking to the quartermaster")
		await keeps("in the middle of a talk",true)
		game.player.set_paused(false)
		game.ticket.close()
	else:
		check(false,"talk to the quartermaster")
	await wait(5)

	# The phone closed it. Continue from the title.
	var story: Dictionary = game.story.snapshot()
	var caps: int = game.bag.count("caps")
	var at: Vector3 = game.player.position
	game.bag.exchange({"caps":-caps})
	game.player.position += Vector3(4,0,0)
	check(game.saves.load_game() and game.bag.count("caps")==caps and game.story.snapshot()==story and game.player.position.distance_to(at)<.5,"Continue brings back the same pockets, story and place")
	print("RESULT passed=%d failed=%d" % [passed,failed])
	quit(int(failed>0))
