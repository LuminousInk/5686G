extends SceneTree
# Private R6 only. Actual gameplay damage + HUD property witness, no render/device claim.
var game
var hud
var failed := 0
var passed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("PASS ",what)
	else:
		failed += 1
		push_error("FAIL "+what)

func frames(n: int = 3) -> void:
	for i in range(n):
		await process_frame

func refresh() -> void:
	hud.update_info(game)

func flashing() -> bool:
	return hud.damage_until>Time.get_ticks_msec() and hud.damage_hp==game.hp and hud.labels.hp.get_theme_color("font_color")==HudArt.ALARM and hud.art.health_tint==HudArt.ALARM

func normal_label_bar() -> bool:
	return hud.damage_until==0 and hud.damage_hp==-1 and hud.labels.hp.get_theme_color("font_color")==HudArt.INK and hud.art.health_tint==HudArt.INK

func expire() -> void:
	var deadline: int = hud.damage_until+30
	while Time.get_ticks_msec()<deadline:
		await process_frame
	refresh()

func run() -> void:
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	current_scene = zone
	game = zone.get_node("Game")
	await frames(10)
	hud = game.hud
	var touch = game.get_node_or_null("TouchControls")
	check(is_instance_valid(touch) and touch.enabled,"real mobile HUD path via --touch-controls")
	refresh()
	check(game.hp>80 and normal_label_bar(),"normal initial HP label/ticks")
	var initial_hp: int = game.hp
	var initial_hit: int = game.hit
	game.damage(7)
	refresh()
	check(game.hp==initial_hp-7 and flashing(),"actual on-foot HP loss changes existing label and tick color")
	check(game.hit==initial_hit and hud.art.pulse==float(game.hit)/9.0,"existing outgoing response unaffected")
	check(hud.damage_until-Time.get_ticks_msec()<=450,"bounded pulse deadline")
	await expire()
	check(normal_label_bar(),"actual monotonic deadline expires to amber")
	var before_hp: int = game.hp
	game.invincible = true
	game.damage(11)
	refresh()
	check(game.hp==before_hp and normal_label_bar(),"invincible damage leaves HP and pulse unchanged")
	game.invincible = false
	game.progress.gain(100)
	check(game.pick_perk("toughness") and game.progress.bonus("resist")==2,"actual legal resistance perk setup")
	game.damage(2)
	refresh()
	check(game.hp==before_hp and normal_label_bar(),"fully resisted actual damage does not flash")
	game.damage(5)
	refresh()
	check(game.hp==before_hp-3 and flashing(),"partly resisted actual loss does flash")
	var hurt_hp: int = game.hp
	check(game.heal() and game.hp>hurt_hp,"existing food heal changes actual HP")
	refresh()
	check(normal_label_bar(),"actual heal cancels flash; no fake damage")
	# Build in-memory actual checkpoint, never write or load the player's slot.
	game.damage(8)
	refresh()
	check(flashing(),"fresh actual loss before checkpoint restore")
	var checkpoint_hp: int = game.hp
	var checkpoint := JSON.stringify(game.saves.snapshot(),"",true,true)
	check(not SaveManager.decode(checkpoint).is_empty(),"actual in-memory checkpoint schema")
	check(not game.saves.restore("{}") and hud.damage_hp==checkpoint_hp,"rejected restore does not reset valid response")
	var restored: bool = game.saves.restore(checkpoint)
	check(restored and game.hp==checkpoint_hp and hud.damage_until==0 and hud.damage_hp==-1,"successful same-HP checkpoint restore explicitly clears transient response")
	refresh()
	check(normal_label_bar(),"same-HP restore amber after refresh")
	await frames()
	# Heal, then restore the previous lower HP: a load-induced loss isn't a hit.
	check(game.heal() and game.hp>checkpoint_hp,"actual heal before lower-HP restore")
	refresh()
	check(normal_label_bar(),"second real heal stays amber")
	check(game.saves.restore(checkpoint) and game.hp==checkpoint_hp,"actual lower-HP restore sets saved HP")
	refresh()
	check(normal_label_bar(),"lower-HP restore is not incoming damage")
	await frames()
	# Exact existing vehicle enter path, fixture-only proximity; no controls changed.
	var foot_pos: Vector3 = game.player.position
	game.player.position = game.car.position+Vector3(2,0,0)
	check(game.car.enter_vehicle() and game.car.driving,"actual vehicle enter")
	refresh()
	var hull: int = game.car.hp
	var player_hp: int = game.hp
	game.damage(6)
	refresh()
	check(game.car.hp==hull-6 and game.hp==player_hp and normal_label_bar(),"actual hull loss does not flash player HP")
	game.car.leave(foot_pos)
	await frames()
	# Existing low-HP tint is preserved; tick red is only transient.
	game.damage(game.hp-20+game.progress.bonus("resist"))
	refresh()
	check(game.hp==20 and flashing(),"actual low-health damage triggers same short feedback")
	await expire()
	check(hud.damage_until==0 and hud.damage_hp==-1 and hud.labels.hp.get_theme_color("font_color")==HudArt.ALARM and hud.art.health_tint==HudArt.INK,"prior persistent low-HP label red with ordinary amber bar")
	print("R6_HP_FEEDBACK_NATIVE_HEADLESS_RESULT passed=",passed," failed=",failed," graphical_device_proof=false")
	quit(0 if failed==0 else 1)

