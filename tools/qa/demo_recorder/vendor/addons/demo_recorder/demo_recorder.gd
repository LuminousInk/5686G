extends Node
## DemoRecorder: records player input per physics tick into a text .gddemo file
## and plays it back deterministically (Half-Life-style demos for Godot 4).
##
## Add as an autoload named "DemoRecorder" (the editor plugin does this), then:
##   F5 record/stop, F6 play newest, F7 marker, F8 debug pause, F9 step one tick.
## Command line (after "--"):
##   --demo-record[=path]  --demo-record-ticks=N  --demo-play=path  --demo-quit
##   --demo-mode=events|actions  --demo-trace=path.csv  --demo-stop-at=N
##   --demo-watch="label = target :: expr;..."  --demo-watch-file=path

signal recording_started(path: String)
signal recording_stopped(path: String)
signal playback_started(path: String)
signal playback_finished(summary: Dictionary)
signal marker_reached(tick: int, text: String)
## Emitted when a recording is requested; put anything needed to rebuild the state in `custom`.
signal header_requested(custom: Dictionary)
## Emitted before playback restarts the scene, with the recording's `custom` data.
signal header_loaded(custom: Dictionary)
## Emitted when it is safe to inject input for `next_tick` (is_action_just_pressed lines up).
signal input_window(next_tick: int)

const Settings := preload("settings.gd")
const DemoFile := preload("demo_file.gd")
const EventCodec := preload("event_codec.gd")
const WatchList := preload("watch_list.gd")
const OverlayScript := preload("overlay.gd")
const LOG := "[DemoRecorder] "

enum State { IDLE, ARM_RECORD, RECORDING, ARM_PLAY, PLAYING }

var state: State = State.IDLE
## Last tick that started (1-based while recording or playing).
var tick: int = 0
## Watches used for the trace CSV and the desync checksum.
var watches: WatchList = WatchList.new()

var _cmd := {}
var _headless := false
var _toast := ""
var _toast_until := 0
var _overlay: OverlayScript
var _hotkeys := {}

# Shared recording/playback state.
var _path := ""
var _restart := false
var _restart_path := ""
var _seed := 0
var _trace: FileAccess
var _row_notes := PackedStringArray()
var _sync_count := 0
var _sync_interval := 1
var _last_scene := ""
var _quit_on_end := false
var _stop_at := 0

# Recording.
var _file: FileAccess
var _actions: Array[StringName] = []
var _last_state := {}
var _pending_events: Array[Dictionary] = []
var _record_raw := true
var _record_motion := true
var _freeze_buffer: Array[InputEvent] = []

# Playback.
var _demo: DemoFile
var _injected_tick := -1
var _mode := "events"
var _correct := true
var _expected := {}
var _held := {}
var _summary := {}
var _missing_actions := {}
var _injecting := false

# Debug pause: decided at the end of a tick so injected input never goes stale.
var _debug_paused := false
var _step_requested := false
var _run_next := true
var _frozen := false
var _game_paused := false
var _fix_physics := false


class _Tail extends Node:
	var recorder: Object

	func _physics_process(_delta: float) -> void:
		recorder.call("_end_of_frame")


func _ready() -> void:
	# Godot 4.2 times just-pressed for injected input differently; playback would drift by a tick.
	if int(Engine.get_version_info().get("hex", 0)) < 0x040300:
		push_error(LOG + "requires Godot 4.3 or newer; disabled")
		set_physics_process(false)
		set_process(false)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -1000000
	var tail := _Tail.new()
	tail.name = "TickTail"
	tail.recorder = self
	tail.process_mode = Node.PROCESS_MODE_ALWAYS
	tail.process_physics_priority = 1000000
	add_child(tail)
	_headless = DisplayServer.get_name() == "headless"
	if not _headless and Settings.get_value("overlay/enabled"):
		_overlay = OverlayScript.new()
		add_child(_overlay)
	for key: String in ["record", "play_last", "marker", "pause", "step"]:
		var code := OS.find_keycode_from_string(String(Settings.get_value("hotkeys/" + key)))
		if code != KEY_NONE:
			_hotkeys[code] = key
	get_tree().root.window_input.connect(_on_window_input)
	_parse_cmdline()
	_load_watches(watches)
	if _cmd.has("demo-play"):
		play(_cmd["demo-play"], {"quit": _cmd.has("demo-quit"), "trace": _cmd.get("demo-trace", ""),
			"mode": _cmd.get("demo-mode", ""), "stop_at": int(_cmd.get("demo-stop-at", "0"))})
	elif _cmd.has("demo-record"):
		record(_cmd["demo-record"], {"restart": false, "start": "boot", "quit": _cmd.has("demo-quit"),
			"stop_at": int(_cmd.get("demo-record-ticks", "0"))})


func _exit_tree() -> void:
	stop()


# ─── Public API ───

func is_recording() -> bool:
	return state == State.RECORDING or state == State.ARM_RECORD


func is_playing() -> bool:
	return state == State.PLAYING or state == State.ARM_PLAY


func is_active() -> bool:
	return state != State.IDLE


func get_tick() -> int:
	return tick


## Adds a watch ("label = target :: expression"). Returns "" or an error.
func add_watch(spec: String) -> String:
	var err := watches.add_spec(spec)
	if not err.is_empty():
		push_warning(LOG + err)
	return err


## Starts recording. `path` defaults to the output dir. Options: restart (bool),
## start (String), stop_at (int ticks), quit (bool). Returns the demo path.
func record(path := "", options := {}) -> String:
	stop()
	if path.is_empty():
		path = _new_demo_path()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		push_error(LOG + "cannot write %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return ""
	_path = path
	var current := get_tree().current_scene
	_restart = bool(options.get("restart", Settings.get_value("record/restart_scene")))
	if _restart and (current == null or current.scene_file_path.is_empty()):
		push_warning(LOG + "current scene has no file; recording without a restart")
		_restart = false
	_stop_at = int(options.get("stop_at", 0))
	_quit_on_end = bool(options.get("quit", false))
	_record_raw = Settings.get_value("record/raw_events")
	_record_motion = Settings.get_value("record/mouse_motion")
	_sync_interval = Settings.get_value("trace/sync_interval")
	_pending_events.clear()
	var custom := {}
	header_requested.emit(custom)
	_summary = {"start": String(options.get("start", "scene" if _restart else "now")), "custom": custom}
	_seed = 0
	if Settings.get_value("record/seed_rng"):
		_seed = (randi() ^ Time.get_ticks_usec()) & 0x7fffffff
	_freeze_buffer.clear()
	_arm(_restart, current.scene_file_path if _restart else "")
	state = State.ARM_RECORD
	return path


## Plays a demo. Options: mode ("events"/"actions"), trace (csv path), quit (bool), stop_at (int).
func play(path: String, options := {}) -> bool:
	stop()
	_quit_on_end = bool(options.get("quit", false))
	var demo := DemoFile.new()
	demo.load_file(path)
	if not demo.errors.is_empty():
		for e: String in demo.errors:
			push_error(LOG + e)
		if _quit_on_end:
			get_tree().quit(3)
		return false
	_demo = demo
	_path = path
	var h: Dictionary = demo.header
	_mode = String(options.get("mode", ""))
	if _mode.is_empty():
		_mode = Settings.get_value("playback/mode")
	if not demo.has_events:
		_mode = "actions"
	_correct = Settings.get_value("playback/correct_actions")
	_stop_at = int(options.get("stop_at", 0))
	_summary = {"path": path, "mode": _mode, "end_tick": demo.end_tick, "sync_checked": 0, "sync_failed": 0,
		"first_desync": 0, "corrections": 0, "scene_mismatches": 0, "markers": [], "aborted": false}
	var tps := int(h.get("physics_ticks_per_second", Engine.physics_ticks_per_second))
	if tps != Engine.physics_ticks_per_second:
		push_warning(LOG + "demo was recorded at %d ticks/s, engine runs %d" % [tps, Engine.physics_ticks_per_second])
	header_loaded.emit(h.get("custom", {}))
	# Recorded watches first: the checksum covers exactly those.
	watches = WatchList.new()
	for spec: String in h.get("watch", []):
		watches.add_spec(spec)
	_sync_count = watches.labels.size()
	_load_watches(watches)
	_seed = int(h.get("seed", 0))
	_release_all()
	_expected.clear()
	_held.clear()
	_missing_actions.clear()
	_open_trace(String(options.get("trace", "")))
	_injected_tick = -1
	var scene := String(h.get("scene", ""))
	_arm(bool(h.get("restart", false)) and not scene.is_empty(), scene)
	state = State.ARM_PLAY
	return true


## Stops recording or playback (no-op when idle).
func stop() -> void:
	match state:
		State.ARM_RECORD, State.RECORDING:
			_finish_recording()
		State.ARM_PLAY, State.PLAYING:
			_summary["aborted"] = true
			_finish_playback()


## Drops a marker before the next tick (shown on that tick's trace row).
func mark(text := "") -> void:
	if text.is_empty():
		text = "marker"
	text = text.replace("\n", " ")
	if state == State.RECORDING and _file:
		_file.store_line("%d #%s" % [tick + 1, text])
		_file.flush()
		_row_notes.append("#" + text)
	print(LOG + "marker at tick %d: %s" % [tick + 1, text])


func set_debug_paused(paused: bool) -> void:
	_debug_paused = paused


func is_debug_paused() -> bool:
	return _debug_paused


## While debug-paused, run exactly one more tick.
func step() -> void:
	if _debug_paused:
		_step_requested = true


# ─── Tick loop ───

func _physics_process(_delta: float) -> void:
	if _fix_physics:
		_fix_physics = false
		_set_physics_active(not get_tree().paused)
	if not _run_next:
		return
	match state:
		State.RECORDING:
			tick += 1
			_record_tick_start()
		State.PLAYING:
			tick += 1


func _end_of_frame() -> void:
	var ran_tick := _run_next
	_run_next = not _debug_paused or _step_requested
	_step_requested = false
	_apply_freeze(ran_tick)
	match state:
		State.ARM_RECORD:
			if _start_scene():
				_begin_recording()
		State.ARM_PLAY:
			if _start_scene():
				_begin_playback()
		State.RECORDING:
			if ran_tick:
				_record_tick_end()
		State.PLAYING:
			if ran_tick:
				_play_tick_end()
	if state == State.PLAYING and _run_next and _injected_tick != tick + 1:
		_inject(tick + 1)
	elif state == State.RECORDING and _run_next and not _freeze_buffer.is_empty():
		_replay_freeze_buffer()


# Pause changes happen here, at the decision, so no input can slip in between.
# The physics servers keep the state of the frame that just ran until the next frame.
func _apply_freeze(ran_tick: bool) -> void:
	var tree := get_tree()
	if not _run_next and not _frozen:
		_frozen = true
		_game_paused = tree.paused
		tree.paused = true
		_set_physics_active(ran_tick and not _game_paused)
		_fix_physics = true
	elif _run_next and _frozen:
		_frozen = false
		tree.paused = _game_paused
		_set_physics_active(false)
		_fix_physics = true


static func _set_physics_active(active: bool) -> void:
	PhysicsServer2D.set_active(active)
	PhysicsServer3D.set_active(active)


func _process(_delta: float) -> void:
	if _overlay == null:
		return
	var tps := float(Engine.physics_ticks_per_second)
	var text := ""
	match state:
		State.ARM_RECORD, State.ARM_PLAY:
			text = "[DEMO] starting..."
		State.RECORDING:
			text = "[REC] t=%d  %.1fs  (%s stop, %s mark)" % [tick, tick / tps, _key_for("record"), _key_for("marker")]
		State.PLAYING:
			text = "[PLAY] t=%d/%d  %s" % [tick, _demo.end_tick, _mode]
	if _debug_paused:
		text += ("  " if text else "") + "[PAUSED] %s step" % _key_for("step")
	if text.is_empty() and Time.get_ticks_msec() < _toast_until:
		text = _toast
	_overlay.show_text(text)


func _show_toast(text: String) -> void:
	_toast = text
	_toast_until = Time.get_ticks_msec() + 5000


# ─── Starting ───

func _arm(restart: bool, scene_path: String) -> void:
	tick = 0
	_restart = restart
	_restart_path = scene_path
	_last_scene = ""
	# Without a restart the RNG is seeded now (from boot: before the main scene's _ready).
	if not restart and _seed != 0:
		seed(_seed)


## Swaps in a fresh scene synchronously at the end of a tick, so recording and
## playback both start the new scene on the very next tick. Returns false on failure.
func _start_scene() -> bool:
	if not _restart:
		return true
	var packed := load(_restart_path) as PackedScene
	if packed == null:
		push_error(LOG + "cannot load scene %s" % _restart_path)
		state = State.IDLE
		if _quit_on_end:
			get_tree().quit(3)
		return false
	var tree := get_tree()
	if _seed != 0:
		seed(_seed)
	var old := tree.current_scene
	if old:
		tree.root.remove_child(old)
		old.queue_free()
	var scene := packed.instantiate()
	tree.root.add_child(scene)
	tree.current_scene = scene
	return true


func _begin_recording() -> void:
	var tree := get_tree()
	_actions.clear()
	var include_ui: bool = Settings.get_value("record/include_ui_actions")
	for a: StringName in InputMap.get_actions():
		var n := String(a)
		if n.begins_with("ui_text_") or (not include_ui and n.begins_with("ui_")):
			continue
		_actions.append(a)
	_last_state.clear()
	var h := {
		"format": DemoFile.VERSION,
		"engine": Engine.get_version_info().get("string", ""),
		"project": ProjectSettings.get_setting("application/config/name", ""),
		"project_version": ProjectSettings.get_setting("application/config/version", ""),
		"scene": tree.current_scene.scene_file_path if tree.current_scene else "",
		"restart": _restart,
		"start": _summary.get("start", ""),
		"physics_ticks_per_second": Engine.physics_ticks_per_second,
		"max_physics_steps_per_frame": Engine.max_physics_steps_per_frame,
		"time_scale": Engine.time_scale,
		"seed": _seed,
		"viewport": [tree.root.size.x, tree.root.size.y],
		"os": OS.get_name(),
		"date": Time.get_datetime_string_from_system(true, true),
		"raw_events": _record_raw,
		"actions": _actions.map(func(a: StringName) -> String: return String(a)),
		"watch": watches.specs(),
		"sync_interval": _sync_interval,
		"custom": _summary.get("custom", {}),
	}
	_file.store_line("%s %d" % [DemoFile.MAGIC, DemoFile.VERSION])
	_file.store_line(DemoFile.header_line(h))
	_file.flush()
	_sync_count = watches.labels.size()
	if Settings.get_value("trace/write_csv") and not watches.is_empty():
		_open_trace(_path.get_basename() + ".trace.csv")
	state = State.RECORDING
	print(LOG + "recording to %s" % ProjectSettings.globalize_path(_path))
	recording_started.emit(_path)


func _begin_playback() -> void:
	state = State.PLAYING
	print(LOG + "playing %s (%d ticks, %s mode)" % [_path, _demo.end_tick, _mode])
	playback_started.emit(_path)


# ─── Recording ───

func _record_tick_start() -> void:
	for d in _pending_events:
		_file.store_line(DemoFile.event_line(tick, d))
	_pending_events.clear()
	var changes := {}
	for a in _actions:
		var s := Input.get_action_strength(a) if Input.is_action_pressed(a) else 0.0
		if Input.is_action_pressed(a) and s <= 0.0:
			s = 1.0
		if not is_equal_approx(s, float(_last_state.get(a, 0.0))):
			changes[a] = s
			if s > 0.0:
				_last_state[a] = s
			else:
				_last_state.erase(a)
	if not changes.is_empty():
		_file.store_line("%d %s" % [tick, DemoFile.action_ops(changes)])


func _record_tick_end() -> void:
	_scene_check()
	var values := _sample_watches(_held_names(_last_state))
	if _sync_interval > 0 and _sync_count > 0 and tick % _sync_interval == 0:
		_file.store_line("%d %%%s" % [tick, WatchList.checksum(values.slice(0, _sync_count))])
	if tick % 60 == 0:
		_file.flush()
	if _stop_at > 0 and tick >= _stop_at:
		stop()


func _finish_recording() -> void:
	var was_recording := state == State.RECORDING
	state = State.IDLE
	_freeze_buffer.clear()
	if _file:
		if was_recording:
			_file.store_line("%d end" % tick)
		_file.close()
		_file = null
	_close_trace()
	if was_recording:
		var shown := ProjectSettings.globalize_path(_path)
		print(LOG + "saved %d ticks to %s" % [tick, shown])
		# Full path is in the console; on screen "demos/<file>" fits low-resolution games.
		var short := _path if _path.begins_with("user://") else _path.get_base_dir().get_file().path_join(_path.get_file())
		_show_toast("[DEMO] saved %s" % short)
		recording_stopped.emit(_path)
	if _quit_on_end:
		get_tree().quit(0)


# ─── Playback ───

func _inject(next_tick: int) -> void:
	_injected_tick = next_tick
	input_window.emit(next_tick)
	_injecting = true
	var injected := false
	for e: Dictionary in _demo.entries(next_tick):
		match e.k:
			"ev":
				if _mode == "events":
					var ev := EventCodec.decode(e.ev)
					if ev:
						_track_held(e.ev, ev)
						Input.parse_input_event(ev)
						injected = true
			"act":
				for a: StringName in e.ops:
					var s: float = e.ops[a]
					if s > 0.0:
						_expected[a] = s
					else:
						_expected.erase(a)
					if _mode == "actions" and _has_action(a):
						if s > 0.0:
							Input.action_press(a, s)
						else:
							Input.action_release(a)
			"mark":
				(_summary["markers"] as Array).append({"tick": next_tick, "text": e.text})
				_row_notes.append("#" + String(e.text))
				print(LOG + "marker at tick %d: %s" % [next_tick, e.text])
				marker_reached.emit(next_tick, e.text)
	if injected:
		Input.flush_buffered_events()
	if _mode == "events":
		_correct_actions(next_tick)
	_injecting = false


func _correct_actions(next_tick: int) -> void:
	var names := {}
	for a: StringName in _expected:
		names[a] = true
	for e: Dictionary in _demo.entries(next_tick):
		if e.k == "act":
			for a: StringName in e.ops:
				names[a] = true
	for a: StringName in names:
		if not _has_action(a):
			continue
		var want := float(_expected.get(a, 0.0))
		var pressed := Input.is_action_pressed(a)
		if pressed == (want > 0.0) and (not pressed or absf(Input.get_action_strength(a) - want) < 0.001):
			continue
		_summary["corrections"] += 1
		if _summary["corrections"] <= 10:
			print(LOG + "tick %d: %s is %s, recorded %s%s" % [next_tick, a, "down" if pressed else "up",
				"down" if want > 0.0 else "up", " (corrected)" if _correct else ""])
		if _correct:
			if want > 0.0:
				Input.action_press(a, want)
			else:
				Input.action_release(a)


func _play_tick_end() -> void:
	_scene_check()
	var values := _sample_watches(_held_names(_expected))
	for e: Dictionary in _demo.entries(tick):
		if e.k == "sync" and _sync_count > 0:
			_summary["sync_checked"] += 1
			var got := WatchList.checksum(values.slice(0, _sync_count))
			if got != e.hash:
				_summary["sync_failed"] += 1
				if _summary["first_desync"] == 0:
					_summary["first_desync"] = tick
					push_warning(LOG + "DESYNC at tick %d (watch checksum %s, recorded %s): %s" % [tick, got, e.hash,
						", ".join(_pairs(values))])
		elif e.k == "scene" and e.path != _last_scene:
			_summary["scene_mismatches"] += 1
			push_warning(LOG + "tick %d: scene is %s, recorded %s" % [tick, _last_scene, e.path])
	if tick >= _demo.end_tick or (_stop_at > 0 and tick >= _stop_at):
		_finish_playback()


func _finish_playback() -> void:
	var was_playing := state == State.PLAYING
	state = State.IDLE
	_release_all()
	_close_trace()
	_summary["ticks"] = tick
	if was_playing or _summary.get("aborted", false):
		var verdict: String = "in sync" if _summary["first_desync"] == 0 else "DESYNC from tick %d" % _summary["first_desync"]
		if _sync_count == 0:
			verdict = "no watches, sync not checked"
		print(LOG + "playback %s: %d/%d ticks, %s, %d sync checks, %d action corrections" % [
			"aborted" if _summary["aborted"] else "done", tick, _summary["end_tick"], verdict,
			_summary["sync_checked"], _summary["corrections"]])
		playback_finished.emit(_summary)
	if _quit_on_end:
		get_tree().quit(2 if _summary.get("first_desync", 0) != 0 else 0)


func _track_held(d: Dictionary, ev: InputEvent) -> void:
	var key := ""
	match String(d.get("t", "")):
		"key":
			key = "key:%d:%d" % [d.get("pk", 0), d.get("k", 0)]
		"mb":
			key = "mb:%d" % d.get("b", 0)
		"jb":
			key = "jb:%d:%d" % [d.get("dev", 0), d.get("b", 0)]
		_:
			return
	if int(d.get("p", 0)) != 0:
		var up: InputEvent = ev.duplicate()
		up.set("pressed", false)
		_held[key] = up
	else:
		_held.erase(key)


func _release_all() -> void:
	_injecting = true
	for k: String in _held:
		Input.parse_input_event(_held[k])
	_held.clear()
	Input.flush_buffered_events()
	for a: StringName in InputMap.get_actions():
		if Input.is_action_pressed(a):
			Input.action_release(a)
	_injecting = false


# ─── Shared helpers ───

func _on_window_input(ev: InputEvent) -> void:
	if _injecting:
		return
	if ev is InputEventKey:
		var k := ev as InputEventKey
		var code := k.keycode if k.keycode != KEY_NONE else k.physical_keycode
		if _hotkeys.has(code):
			if k.pressed and not k.echo:
				_on_hotkey(_hotkeys[code])
			return
	if state != State.RECORDING:
		return
	if _frozen:
		_hold_until_resume(ev)
	if not _record_raw or (ev is InputEventMouseMotion and not _record_motion):
		return
	var d := EventCodec.encode(ev)
	if not d.is_empty():
		_pending_events.append(d)


# Input that arrives while frozen would reach the game with stale just_pressed
# frames (and never reach paused _input handlers). Undo its action effect now
# and re-inject it right before the next tick, exactly as playback does.
func _hold_until_resume(ev: InputEvent) -> void:
	_freeze_buffer.append(ev.duplicate())
	_injecting = true
	for a in _actions:
		if ev.is_action(a):
			var want := float(_last_state.get(a, 0.0))
			if want > 0.0:
				Input.action_press(a, want)
			else:
				Input.action_release(a)
	_injecting = false


func _replay_freeze_buffer() -> void:
	_injecting = true
	for ev in _freeze_buffer:
		Input.parse_input_event(ev)
	Input.flush_buffered_events()
	_injecting = false
	_freeze_buffer.clear()


func _on_hotkey(action: String) -> void:
	match action:
		"record":
			if is_recording():
				stop()
			elif not is_playing():
				record()
		"play_last":
			if is_playing():
				stop()
			elif not is_recording():
				var newest := _newest_demo()
				if newest.is_empty():
					print(LOG + "no demos in %s" % output_dir())
					_show_toast("[DEMO] no demos in %s" % output_dir())
				else:
					play(newest)
		"marker":
			mark("marker")
		"pause":
			_debug_paused = not _debug_paused
		"step":
			step()


func _scene_check() -> void:
	var s := get_tree().current_scene
	var p := s.scene_file_path if s else ""
	if p == _last_scene:
		return
	_last_scene = p
	_row_notes.append(">" + p)
	if state == State.RECORDING:
		_file.store_line("%d >%s" % [tick, p])


func _sample_watches(held: String) -> PackedStringArray:
	var values := watches.sample(get_tree()) if not watches.is_empty() else PackedStringArray()
	if _trace:
		var row := PackedStringArray([str(tick), _csv(held)])
		for v in values:
			row.append(_csv(v))
		row.append(_csv(" ".join(_row_notes)))
		_trace.store_line(",".join(row))
	_row_notes.clear()
	return values


func _open_trace(path: String) -> void:
	_close_trace()
	if path.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	_trace = FileAccess.open(path, FileAccess.WRITE)
	if _trace == null:
		push_warning(LOG + "cannot write trace %s" % path)
		return
	var cols := PackedStringArray(["tick", "held"])
	for l in watches.labels:
		cols.append(_csv(l))
	cols.append("notes")
	_trace.store_line(",".join(cols))


func _close_trace() -> void:
	if _trace:
		_trace.close()
		_trace = null


## Adds project-setting and command-line watches that `list` does not have yet.
func _load_watches(list: WatchList) -> void:
	var specs := PackedStringArray(Settings.get_value("trace/watch"))
	if _cmd.has("demo-watch"):
		specs.append_array(String(_cmd["demo-watch"]).split(";", false))
	if _cmd.has("demo-watch-file"):
		var f := FileAccess.open(_cmd["demo-watch-file"], FileAccess.READ)
		if f:
			specs.append_array(f.get_as_text().split("\n", false))
		else:
			push_warning(LOG + "cannot read watch file %s" % _cmd["demo-watch-file"])
	var existing: PackedStringArray = list.specs()
	for spec in specs:
		var probe := WatchList.new()
		if not probe.add_spec(spec).is_empty() or probe.is_empty():
			if not spec.strip_edges().is_empty() and not spec.strip_edges().begins_with(";"):
				push_warning(LOG + "bad watch: %s" % spec)
			continue
		if probe.specs()[0] in existing:
			continue
		list.add_spec(spec)


func _parse_cmdline() -> void:
	var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	for a in args:
		if not a.begins_with("--demo-"):
			continue
		var eq := a.find("=")
		_cmd[a.substr(2, eq - 2) if eq >= 0 else a.substr(2)] = a.substr(eq + 1) if eq >= 0 else ""


func _new_demo_path() -> String:
	var s := get_tree().current_scene
	var scene := s.scene_file_path.get_file().get_basename() if s and not s.scene_file_path.is_empty() else "demo"
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "").replace(" ", "_").replace("-", "")
	return "%s/%s_%s.gddemo" % [output_dir(), scene, stamp]


## The folder hotkey recordings go to (see the record/output_dir setting).
func output_dir() -> String:
	var dir := String(Settings.get_value("record/output_dir")).strip_edges().trim_suffix("/")
	if dir.contains("{game}"):
		var base := ""
		if OS.has_feature("editor"):
			base = ProjectSettings.globalize_path("res://")
		elif OS.has_feature("windows") or OS.has_feature("linuxbsd"):
			base = OS.get_executable_path().get_base_dir()
		# macOS bundles, mobile and web have no sensible folder next to the game.
		dir = "user://demos" if base.is_empty() else dir.replace("{game}", base.trim_suffix("/"))
	if dir != "user://demos" and not _prepare_dir(dir):
		push_warning(LOG + "cannot write to %s; using user://demos" % dir)
		dir = "user://demos"
		_prepare_dir(dir)
	return dir


# Creates the folder with a .gdignore, so Godot never imports the trace CSVs as translations.
static func _prepare_dir(dir: String) -> bool:
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return false
	var marker := dir.path_join(".gdignore")
	if FileAccess.file_exists(marker):
		return true
	var f := FileAccess.open(marker, FileAccess.WRITE)
	if f == null:
		return false
	f.store_line("Demo recordings: ignored by the Godot importer.")
	return true


func _newest_demo() -> String:
	var dir := output_dir()
	var best := ""
	var best_time := -1
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gddemo"):
			var p := dir.path_join(f)
			var t := FileAccess.get_modified_time(p)
			if t > best_time:
				best_time = t
				best = p
	return best


func _has_action(a: StringName) -> bool:
	if InputMap.has_action(a):
		return true
	if not _missing_actions.has(a):
		_missing_actions[a] = true
		push_warning(LOG + "demo uses action '%s', which this project does not define" % a)
	return false


func _held_names(states: Dictionary) -> String:
	var names := PackedStringArray()
	for a: StringName in states:
		var s: float = states[a]
		names.append(String(a) if s >= 1.0 else "%s=%s" % [a, snappedf(s, 0.01)])
	names.sort()
	return " ".join(names)


func _pairs(values: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for i in mini(values.size(), _sync_count):
		out.append("%s=%s" % [watches.labels[i], values[i]])
	return out


func _key_for(action: String) -> String:
	return String(Settings.get_value("hotkeys/" + action))


static func _csv(v: String) -> String:
	if v.contains(",") or v.contains("\"") or v.contains("\n"):
		return "\"" + v.replace("\"", "\"\"") + "\""
	return v
