extends CanvasLayer

const WINDOW := 600
var label := Label.new()
var output := ""
var frames := PackedFloat64Array()
var cursor := 0
var last := 0
var loading_last := 0
var loading_peak := 0
var trip_peak := 0
var refresh := 0
var latest := {}

func _ready() -> void:
	layer = 140
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Sample before the desk's process_frame continuations. Waiting for
	# _process would miss the first scene instantiation or activation.
	get_tree().process_frame.connect(sample_loading)
	label.position = Vector2(18,76)
	label.add_theme_constant_override("outline_size",6)
	add_child(label)
	label.hide()
	var args := OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	var i := args.find("--perf-log")
	if i>=0 and i+1<args.size():
		output = args[i+1]

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F10:
		label.visible = not label.visible
		refresh = 0
		get_viewport().set_input_as_handled()

func sample_loading() -> void:
	var loading: bool = get_parent().menu.loading
	if not loading and not loading_last:
		return
	var now := Time.get_ticks_usec()
	# Include the last interval before resume and any scheduling delays.
	if loading_last:
		trip_peak = maxi(trip_peak,now-loading_last)
		loading_peak = maxi(loading_peak,trip_peak)
	else:
		trip_peak = 0
	loading_last = now if loading else 0

func _process(_dt: float) -> void:
	var host = get_parent()
	var now := Time.get_ticks_usec()
	if not host.game or get_tree().paused or host.menu.loading:
		last = 0
		return
	if last>0:
		var elapsed := (now-last)/1000.
		if frames.size()<WINDOW:
			frames.append(elapsed)
		else:
			frames[cursor] = elapsed
		cursor = (cursor+1)%WINDOW
	last = now
	if now>=refresh and (label.visible or output!=""):
		refresh = now+500000
		update_stats()

func update_stats() -> void:
	if frames.is_empty():
		return
	var sorted := frames.duplicate()
	sorted.sort()
	var total := 0.
	for value in sorted:
		total += value
	var b = get_parent().game.corridor.budget
	latest = {
		"avg_fps": 1000.*frames.size()/maxf(.001,total),
		"p99_frame_ms": sorted[ceili(.99*sorted.size())-1],
		"sector_publish_peak_ms": b.sector_peak/1000.,
		"city_publish_peak_ms": b.city_peak/1000.,
		"combined_peak_ms": b.peak/1000.,
		"over_budget_updates": b.over, "updates": b.updates,
		"travel_publish_budget_ms": b.TRAVEL_US/1000.,
		"travel_publish_peak_ms": b.travel_peak/1000.,
		"travel_publish_pumps": b.travel_pumps,
		"travel_publish_over_budget": b.travel_over,
		"travel_sector_peak_ms": b.travel_sector_peak/1000.,
		"travel_city_peak_ms": b.travel_city_peak/1000.,
		"loading_frame_peak_ms": loading_peak/1000.,
		"last_loading_frame_peak_ms": trip_peak/1000.,
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"vram_bytes": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	}
	label.text = ("%.1f FPS    p99 %.2f ms\nSector %.3f    City %.3f ms    Over %d\n%d draws    %d primitives    %.1f MiB" %
		[latest.avg_fps,latest.p99_frame_ms,latest.sector_publish_peak_ms,latest.city_publish_peak_ms,
		b.over,latest.draw_calls,latest.primitives,latest.vram_bytes/1048576.])
	if b.travel_pumps:
		label.text += ("\nTravel publish peak %.2f ms    Over %.1f ms    %d/%d\nLoading frame peak    Last %.1f ms    All %.1f ms" %
			[latest.travel_publish_peak_ms,latest.travel_publish_budget_ms,b.travel_over,b.travel_pumps,
			latest.last_loading_frame_peak_ms,latest.loading_frame_peak_ms])
	if output!="":
		var file := FileAccess.open(output,FileAccess.WRITE)
		if file:
			file.store_line(JSON.stringify(latest,"  "))
		else:
			push_warning("Cannot write performance log "+output)
			output = ""

func _exit_tree() -> void:
	if output!="" and get_parent().game:
		update_stats()
