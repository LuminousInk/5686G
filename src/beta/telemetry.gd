extends CanvasLayer

var label := Label.new()
var started := 0
var frames := 0


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 125
	label.position = Vector2(16,16)
	label.add_theme_color_override("font_color",Color("ffce70"))
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0,0,0,.85)
	panel.set_content_margin_all(8)
	label.add_theme_stylebox_override("normal",panel)
	add_child(label)
	hide()
	set_process(false)


func _input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F10:
		visible = not visible
		set_process(visible)
		started = Time.get_ticks_usec()
		frames = 0
		get_viewport().set_input_as_handled()


func _process(_delta):
	frames += 1
	var now := Time.get_ticks_usec()
	var elapsed := (now-started)*.001
	if elapsed<300:
		return
	var calls := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var memory := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	label.text = "%.1f FPS   %.2f ms   %d draws   %.0f MiB VRAM" % [
		frames*1000/elapsed,elapsed/frames,calls,memory/1048576]
	started = now
	frames = 0
