extends SceneTree
var game
var player
var touch
var failed := 0
var passed := 0
func _initialize() -> void:
	run.call_deferred()
func check(ok: bool, label: String) -> void:
	if ok:
		passed+=1
		print("PASS ",label)
	else:
		failed+=1
		push_error("FAIL "+label)
func frame(n: int = 2) -> void:
	for i in range(n):
		await process_frame
func press(idx: int, point: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index=idx
	e.position=point
	e.pressed=down
	touch._input(e)
func drag(idx: int, point: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index=idx
	e.position=point
	e.relative=rel
	touch._input(e)
func center(id: String) -> Vector2:
	for b in touch.buttons:
		if b.id==id: return b.rect.get_center()
	check(false,"missing button "+id)
	return Vector2(-100,-100)
func tap(id: String) -> void:
	var point := center(id)
	press(5,point,true)
	press(5,point,false)
	await frame()
func run() -> void:
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	current_scene=zone
	game=zone.get_node("Game")
	player=zone.get_node("Player")
	touch=game.get_node_or_null("TouchControls")
	if not is_instance_valid(touch) or not touch.enabled:
		check(false,"actual touch controls active")
		quit(1)
		return
	await frame(10)
	check(touch.enabled and touch.mode=="walk" and touch.buttons.size()==8,"touch overlay active, on-foot buttons")
	var first: Vector3=player.position
	var rot: float=player.rotation.y
	var pos: Vector2=touch.stick_center+Vector2(0,-32)
	press(1,pos,true)
	var look:=Vector2(touch.overlay.size.x*.55,touch.overlay.size.y*.4)
	press(2,look,true)
	drag(2,look+Vector2(20,4),Vector2(20,4))
	await frame(30)
	check(touch.axis.y<-.2 and player.position.distance_to(first)>.4,"actual controller moved from touch stick")
	check(absf(player.rotation.y-rot)>.005,"independent second touch looked")
	press(1,pos,false);press(2,look,false)
	await frame()
	check(touch.axis==Vector2.ZERO and touch.stick_owner==-1 and touch.look_owner==-1,"touch release clears held movement/look")
	var aim_point:=center("aim")
	press(3,aim_point,true)
	check(game.armory.aiming,"aim touches actual armory")
	press(3,aim_point,false)
	check(not game.armory.aiming,"aim release")
	var loaded: int=game.rounds
	await tap("fire")
	check(game.rounds==loaded-1,"actual shot from touch Fire")
	await tap("reload")
	check(game.rounds==loaded,"actual touch reload")
	var gun: String=game.weapon.id
	await tap("weapon")
	check(game.weapon.id!=gun,"weapon cycle")
	await tap("pad")
	check(game.pad.tab==0 and touch.mode=="pad","Field Pad opens")
	await tap("next")
	check(game.pad.tab==1,"Field Pad next tab")
	await tap("close")
	check(game.pad.tab==-1 and game.modal.is_empty() and touch.mode=="walk","Field Pad closes")
	await tap("pause")
	check(paused and touch.mode=="pause","pause touch")
	await tap("resume")
	check(not paused and touch.mode=="walk","resume touch")
	await tap("pause")
	await tap("build")
	check(not paused and touch.mode=="build" and game.yard.selected>=0,"build accessible from touch menu")
	await tap("close")
	check(touch.mode=="walk" and game.yard.selected<0,"build cancel touch")
	await tap("pause")
	await tap("openatlas")
	check(touch.mode=="atlas" and game.corridor.atlas.visible,"atlas accessible from menu")
	await tap("close")
	check(touch.mode=="walk" and not game.corridor.atlas.visible,"atlas closes")
	# Exact source test pose. Actual contextual ray and touch Use must advance.
	player.position=Vector3(-8,.003,-15)
	player.rotation.y=0
	player.camera.rotation.x=-.36
	await frame(10)
	check(game.focus()=="Talk to Ticket","actual Ticket ray")
	await tap("interact")
	check(not game.modal.is_empty() and touch.mode=="talk","touch contextual Ticket interaction")
	var offer: int=game.ticket.choices.find("offer")+1
	check(offer>0,"actual quest offer")
	await tap(str(offer))
	await tap("1")
	check(game.ticket.quest.stage=="inspect","touch quest accepted")
	if touch.mode=="talk": await tap("close")
	check(touch.mode=="walk","close accepted quest dialogue")
	await tap("pad")
	check(game.pad.tab==0,"post-quest Field Pad accessible")
	# Use only a new disposable checkpoint, never the player's normal save.
	await tap("close")
	game.saves.slot="user://touch-death-retry-proof.json"
	if FileAccess.file_exists(game.saves.slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.saves.slot))
	await tap("pause")
	await tap("save")
	var saved_hp: int=game.hp
	var save_text=FileAccess.get_file_as_string(game.saves.slot)
	check(not save_text.is_empty() and not SaveManager.decode(save_text).is_empty(),"actual touch checkpoint for death regression")

	await tap("pad")
	check(touch.mode=="pad","Field Pad open before fatal damage")
	await death_retry("Field Pad",saved_hp,save_text)

	# The same actual Ticket ray/Use route still opens the quest dialogue.
	await tap("interact")
	check(touch.mode=="talk","Ticket dialogue open before fatal damage")
	await death_retry("Ticket dialogue",saved_hp,save_text)

	# These fixtures call the exact existing panel open handlers, isolated
	# from unrelated world-ray positioning. Retry itself is actual touch.
	game.armory.open()
	await frame()
	check(touch.mode=="bench" and game.armory.active,"weapon bench open before fatal damage")
	await death_retry("bench",saved_hp,save_text)
	game.car.bay.open("trunk")
	await frame()
	check(touch.mode=="bay" and game.car.bay.screen=="trunk","vehicle bay open before fatal damage")
	await death_retry("vehicle bay",saved_hp,save_text)

	await tap("pause")
	await tap("overview")
	check(touch.mode=="overview" and game.overview.visible,"overview open before fatal damage")
	await death_retry("overview",saved_hp,save_text)

	# Back never silently quits or retries. It uses the existing close/menu route.
	check(ProjectSettings.get_setting("application/config/quit_on_go_back")==false,"Android Back autoquit disabled")
	await tap("pad")
	touch._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frame()
	check(touch.mode=="walk" and game.pad.tab==-1,"Android Back closes Field Pad")
	touch._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frame()
	check(touch.mode=="pause" and paused,"Android Back opens menu")
	touch._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frame()
	check(touch.mode=="walk" and not paused,"Android Back resumes from menu")
	await tap("pad")
	game.damage(game.hp+250)
	await frame()
	touch._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frame()
	check(game.hp==0 and touch.mode=="dead" and game.pad.tab==-1,"Android Back on death closes panel but does not retry")
	await tap("load")
	check(game.hp==saved_hp and touch.mode=="walk","explicit retry still loads after Back")
	check(FileAccess.get_file_as_string(game.saves.slot)==save_text,"all death retries preserve exact checkpoint bytes")

	# No existing save: exact original F9 reloads the current scene.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.saves.slot))
	await tap("pad")
	game.damage(game.hp+250)
	await frame()
	var old_zone_id=current_scene.get_instance_id()
	var retry_point=center("load")
	press(5,retry_point,true)
	# Reload may free the old TouchControls immediately; do not send its release.
	await frame(12)
	check(is_instance_valid(current_scene) and current_scene.get_instance_id()!=old_zone_id and current_scene.get_node("Game").hp>0,"no-checkpoint death retry reloads scene")
	print("TOUCH_RESULT passed=",passed," failed=",failed)
	quit(0 if failed==0 else 1)


func death_retry(label: String, saved_hp: int, save_text: String) -> void:
	game.damage(game.hp+250)
	await frame()
	check(game.hp==0 and touch.mode=="dead",label+" fatal damage exposes Retry")
	await tap("load")
	check(game.hp==saved_hp and touch.mode=="walk" and not paused
		and game.pad.tab==-1 and game.modal.is_empty() and not game.armory.active
		and game.car.bay.screen.is_empty() and not game.corridor.atlas.visible
		and not game.overview.visible and game.yard.selected<0,label+" actual touch Retry loads and clears state")
	check(FileAccess.get_file_as_string(game.saves.slot)==save_text,label+" exact saved bytes unchanged")
