extends SceneTree
# Test-only focused native Front modal touch routing. Real Front.take and
# ThumbGestures.press/lift are used. Stub only the downstream retry and quit
# effects; never boot Game or a campaign/save, and never produce user footage.
class FrontProbe extends Front:
	var retries := 0
	var leaves := 0
	var native_draws := 0
	func _draw() -> void:
		super._draw()
		native_draws += 1
	func retry() -> void:
		retries += 1
	func leave() -> void:
		leaves += 1
	func saved_game() -> bool:
		return false

class TouchProbe extends Thumbs:
	# Same mouse event as real Thumbs.click after the existing non-Watch
	# front-mode dispatch. No world/PlayerInput is needed for this focused gate.
	var consumed := false
	func click(at: Vector2) -> void:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = true
		e.position = at
		consumed = front.take(e)

var failures := 0
var checks := 0
var f: FrontProbe
var t: TouchProbe


func _initialize() -> void:
	run.call_deferred()


func gate(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("FRONT_TOUCH_", "PASS " if ok else "FAIL ",label)


func draw_state(state: String) -> bool:
	var prior := f.native_draws
	f.show_state(state)
	# Allow the actual CanvasItem notification (instrumented count, no manual draw).
	# Desktop intentionally draws no touch-specific hit rectangles.
	for i in 12:
		await process_frame
		if f.native_draws>prior:
			return f.size==Vector2(480,320) and (not f.spots.is_empty() if Front.touch else f.spots.is_empty())
	return false


func explicit_key(code: int) -> bool:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	return f.take(event)


func mouse(at: Vector2) -> bool:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = at
	return f.take(event)


func retry_center() -> Vector2:
	for hit in f.spots:
		if int(hit.key)==KEY_ENTER:
			return hit.rect.get_center()
	return Vector2.INF


func hit_any(at: Vector2) -> bool:
	for hit in f.spots:
		if hit.rect.has_point(at):
			return true
	return false


func run() -> void:
	var xdg := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if xdg.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(xdg+"/"):
		gate(false,"isolated data path, no user save")
		quit(2)
		return
	# A real native viewport with mobile-sized logical surface; no hardware target claim.
	root.size = Vector2i(480,320)
	f = FrontProbe.new()
	f.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(f)
	# A standalone root Control has no parent Control to provide anchored size.
	# Use the exact fixture logical canvas, independent of headless Window size.
	f.set_anchors_preset(Control.PRESET_TOP_LEFT)
	f.position = Vector2.ZERO
	f.size = Vector2(480,320)
	print("FRONT_TOUCH_CANVAS size=",f.size)
	f.set_process(false)
	f.set_physics_process(false)
	Front.touch = true
	t = TouchProbe.new()
	t.front = f
	t.mode = "front"
	t.size = f.size
	var blank := f.size-Vector2(2,2)

	gate(await draw_state("dead"),"actual native retry page hit rectangles drawn")
	var retry := retry_center()
	gate(retry.is_finite() and not hit_any(blank),"exact explicit native retry hit separate from blank point")
	if not retry.is_finite() or hit_any(blank):
		t.free()
		f.free()
		quit(2)
		return
	var before := f.retries
	t.press(1,blank)
	t.lift(1,blank,true)
	gate(t.consumed and f.state=="dead" and f.retries==before and paused,"blank raw touch/cancel consumed without retry or state change")
	gate(await draw_state("dead"),"rebuild actual retry page")
	retry = retry_center()
	before = f.retries
	t.press(2,retry)
	t.lift(2,retry,false)
	gate(t.consumed and f.state.is_empty() and f.retries==before+1 and not paused,"actual visible retry activates exactly once")

	gate(await draw_state("dead"),"actual previous hit geometry is drawn")
	retry = retry_center()
	before = f.retries
	# No frame/draw between state change and old pointer, as in actual event burst.
	f.show_state("won")
	gate(f.spots.is_empty(),"state transition invalidates previous hit rectangles synchronously")
	t.press(3,retry)
	t.lift(3,retry,false)
	gate(t.consumed and f.state=="won" and f.retries==before and paused,"old retry hit cannot enter the new modal before redraw")

	gate(await draw_state("dead"),"keyboard parity page")
	before = f.retries
	gate(explicit_key(KEY_ENTER) and f.state.is_empty() and f.retries==before+1 and not paused,"keyboard Enter still activates retry exactly once")

	Front.touch = false
	gate(await draw_state("dead"),"desktop pointer parity page")
	before = f.retries
	gate(mouse(blank) and f.state.is_empty() and f.retries==before+1 and not paused,"existing desktop blank click behavior preserved")
	gate(not mouse(blank),"empty Front does not consume normal world pointer")
	gate(f.leaves==0,"no unintended quit")
	t.free()
	f.free()
	paused = false
	print("FRONT_TOUCH_RESULT checks=",checks," failed=",failures)
	quit(0 if failures==0 else 2)
