extends "res://tests/first_watch_hud_entry.gd"

# Same isolated touch campaign as first_watch_hud_entry.gd. Continue through
# the player's Settings, Stock and work order panels without granting supplies.
const Prefs = preload("res://first_watch/ui/preferences.gd")
const Labels = preload("res://first_watch/ui/wayfinding_layout.gd")
const Way = preload("res://first_watch/ui/wayfinding.gd")
var session
var watch
var hud
var thumbs: Thumbs


func tap(at: Vector2) -> void:
	touch(at,true)
	await process_frame
	touch(at,false)
	for frame in 3:
		await process_frame


func button(id: String) -> bool:
	for pad in thumbs.pads:
		if pad.id==id:
			await tap(pad.at)
			return true
	return false


func select_row(panel, id: String) -> bool:
	if not panel.visible or not panel.targets.has(id):
		return false
	await tap(panel.get_global_transform_with_canvas()*panel.targets[id].get_center())
	return true


func presentation() -> bool:
	if not await button("Escape") or not await select_row(watch.pause,"settings"):
		return false
	for option in ["+motion","+contrast","+text","+text","back"]:
		if not await select_row(watch.pause.options,option):
			return false
	if not await select_row(watch.pause,"resume"):
		return false
	return hud.visible and Prefs.options.motion==1 and Prefs.options.contrast==1 and Prefs.options.text==2


func track_breaker() -> bool:
	var book = watch.logbook
	if not await button("Tab") or not await select_row(book,"tab:3"):
		return false
	for page in 5:
		if book.targets.has("breaker"):
			break
		if not await select_row(book,"list_next"):
			return false
	if not await select_row(book,"breaker") or not await select_row(book,"commit"):
		return false
	return hud.visible and session.convoy.tracked=="breaker" and hud.pin=="breaker"


func clear_cards() -> bool:
	var occupied: Array = hud.layout.blocked
	var start := Labels.controls(hud,thumbs).size()
	var frame := Rect2(Vector2.ZERO,hud.size)
	for i in range(start,occupied.size()):
		if not frame.encloses(occupied[i]):
			return false
		for j in i:
			if occupied[i].intersects(occupied[j]):
				return false
	for card in hud.layout.cards.values():
		var size := Way.BODY.get_multiline_string_size(card.words,HORIZONTAL_ALIGNMENT_CENTER,
			card.label.size.x,card.px,-1,Labels.BREAKS)
		if size.x>card.label.size.x+.5 or size.y>card.label.size.y+.5 or not card.rect.encloses(card.label):
			return false
		if card.px*root.size.y/hud.size.y<16.:
			return false
	return true


func steer(goal: Vector3) -> void:
	# Read the next visible waypoint or final object's center. Turn the
	# camera only through bounded drags on the open half of the viewport.
	for attempt in 7:
		var eye: Camera3D = session.player.camera
		var local: Vector3 = session.player.global_basis.inverse()*(goal-eye.global_position)
		var pitch := atan2(local.y,Vector2(local.x,local.z).length())
		var turn := Vector2(atan2(local.x,-local.z),eye.rotation.x-pitch)
		if turn.length()<.02:
			break
		var at := thumbs.size*Vector2(.61,.34)
		var drag := InputEventScreenDrag.new()
		var delta: Vector2 = turn*maxf(thumbs.size.x,thumbs.size.y)/(2.5*session.front.feel)
		drag.relative = delta.clamp(-thumbs.size*Vector2(.38,.25),thumbs.size*Vector2(.26,.25))
		drag.position = at+drag.relative
		touch(at,true)
		root.push_input(drag,true)
		touch(drag.position,false)
		await process_frame


func approach(id: String) -> bool:
	for step in 36:
		if watch.field.target()==id:
			break
		await steer(hud.position_3d if hud.turning else watch.camp.aim_at(id))
		for frame in 2:
			await process_frame
		if watch.field.target()==id:
			break
		var stick := Layout.stick_center(thumbs.size)
		var drag := InputEventScreenDrag.new()
		drag.relative = Vector2.UP*Layout.stick_radius(thumbs.size)
		drag.position = stick+drag.relative
		touch(stick,true)
		root.push_input(drag,true)
		for tick in 12:
			await physics_frame
			if watch.field.target()==id:
				break
		touch(drag.position,false)
		for frame in 3:
			await process_frame
	for frame in 4:
		await process_frame
	var cards: Dictionary = hud.layout.cards
	return watch.field.target()==id and hud.action==session.focus() and hud.action==thumbs.walk_focus and \
		cards.has("action") and cards.action.cap=="USE" and not cards.has("bearing") and clear_cards()


func rotate_to(dimensions: Vector2i) -> void:
	root.size = dimensions
	for frame in 4:
		await process_frame


func track_supplies(game) -> bool:
	if not check(phone,"repair route requires LONESTAR_TOUCH=1") or not await super(game):
		return false
	session = game
	watch = game.watch
	hud = watch.overlay
	thumbs = game.front.thumbs
	if not check(await presentation(),"touch settings enable reduced motion, high contrast and extra-large type"):
		return false
	if not check(await track_breaker() and "Salvage breaker box" in hud.layout.cards.bearing.words and clear_cards(),
			"Stock switches the marker from pallets to the breaker in portrait"):
		return false
	if not check(await approach("breaker") and "Breaker box" in hud.layout.cards.action.words,
			"walking and looking by touch reaches the breaker prompt"):
		return false
	if not check(await button("E") and "breaker" in game.convoy.found and hud.pin=="randy"
			and hud.layout.cards.has_all(["notice","bearing"]) and "Wake Randy" in hud.layout.cards.bearing.words
			and "Randy's parts ready" in hud.layout.cards.notice.words and clear_cards(),"salvage shows parts and the new objective"):
		return false
	await rotate_to(Vector2i(480,320))
	if not check(hud.layout.cards.has_all(["notice","bearing"]) and clear_cards(),"landscape retains salvage and bearing"):
		return false
	if not check(await approach("randy") and hud.layout.cards.action.words=="Wake Randy","one reachable Randy prompt"):
		return false
	if not check(await button("E") and not hud.visible and watch.note.actions.has("fix")
			and await select_row(watch.note,"fix"),"touch opens and confirms the actual work order"):
		return false
	for frame in 12:
		await process_frame
	var cards: Dictionary = hud.layout.cards
	if not check("randy" in game.convoy.fixed and hud.visible and not hud.fault and cards.has_all(["action","notice","bearing"])
			and "Randy awake" in cards.notice.words and "-3\u00a0circuitry" in cards.notice.words
			and "Reactor unlocked" in cards.notice.words and clear_cards(),"paid repair and reactor unlock are readable"):
		return false
	var receipt: String = cards.notice.words
	var position: Rect2 = cards.bearing.rect
	await key(KEY_F5)
	for frame in 3:
		await process_frame
	if not check(cards.has_all(["action","notice","save","bearing"]) and cards.notice.words==receipt
			and cards.save.words=="Saved" and cards.bearing.rect==position and clear_cards(),
			"quick save keeps the repair cost, unlock and reduced-motion bearing in place"):
		return false
	await rotate_to(Vector2i(320,480))
	if not check(cards.has_all(["action","notice","save","bearing"]) and cards.notice.words==receipt
			and cards.save.words=="Saved" and clear_cards(),"portrait retains both confirmations clear of touch controls"):
		return false
	for frame in 210:
		if not cards.has("notice"):
			break
		await process_frame
	if not check(not cards.has("notice") and cards.has("save"),"the earlier receipt expires independently"):
		return false
	for frame in 30:
		await process_frame
	return check(not cards.has("save") and cards.has_all(["action","bearing"]) and clear_cards(),
		"save confirmation clears without losing the new prompt or objective")
