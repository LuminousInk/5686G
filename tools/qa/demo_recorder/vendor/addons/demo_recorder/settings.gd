extends RefCounted
## Project settings for the demo recorder, all under `demo_recorder/`.

const PREFIX := "demo_recorder/"

# Each entry: [default, Variant.Type, PropertyHint, hint_string, description]
const DEFAULTS := {
	"hotkeys/record": ["F5", TYPE_STRING, PROPERTY_HINT_NONE, "", "Start/stop recording. Empty disables."],
	"hotkeys/play_last": ["F6", TYPE_STRING, PROPERTY_HINT_NONE, "", "Play the newest demo in the output dir (press again to stop)."],
	"hotkeys/marker": ["F7", TYPE_STRING, PROPERTY_HINT_NONE, "", "Drop a marker at the current tick (\"the bug is here\")."],
	"hotkeys/pause": ["F8", TYPE_STRING, PROPERTY_HINT_NONE, "", "Debug pause: freeze ticks without the game noticing."],
	"hotkeys/step": ["F9", TYPE_STRING, PROPERTY_HINT_NONE, "", "While debug-paused: advance exactly one physics tick."],
	"record/output_dir": ["{game}/demos", TYPE_STRING, PROPERTY_HINT_NONE, "", "Where hotkey recordings are written. {game} is the project folder when run from the editor and the executable's folder in desktop exports; falls back to user://demos when that is not writable."],
	"record/restart_scene": [true, TYPE_BOOL, PROPERTY_HINT_NONE, "", "Reload the current scene when a recording starts, so playback can start from the same state."],
	"record/raw_events": [true, TYPE_BOOL, PROPERTY_HINT_NONE, "", "Record raw InputEvents (keys, buttons, axes, mouse) in addition to action states."],
	"record/mouse_motion": [true, TYPE_BOOL, PROPERTY_HINT_NONE, "", "Record mouse motion events (can be large)."],
	"record/seed_rng": [true, TYPE_BOOL, PROPERTY_HINT_NONE, "", "Seed the global RNG at the start of recording and playback."],
	"record/include_ui_actions": [true, TYPE_BOOL, PROPERTY_HINT_NONE, "", "Record built-in ui_* action states (ui_text_* is always skipped)."],
	"trace/watch": [[], TYPE_PACKED_STRING_ARRAY, PROPERTY_HINT_NONE, "", "State probes: \"label = target :: expression\". Target: /root/abs/path, path relative to the current scene, group:name, or scene."],
	"trace/sync_interval": [1, TYPE_INT, PROPERTY_HINT_RANGE, "0,600", "Write a desync checksum of the watches every N ticks (0 = never)."],
	"trace/write_csv": [true, TYPE_BOOL, PROPERTY_HINT_NONE, "", "Write <demo>.trace.csv (one row per tick) when watches are set."],
	"playback/mode": ["events", TYPE_STRING, PROPERTY_HINT_ENUM, "events,actions", "events: replay raw InputEvents (covers _input handlers) and correct action states; actions: replay action states only."],
	"playback/correct_actions": [true, TYPE_BOOL, PROPERTY_HINT_NONE, "", "In events mode, force action states to the recorded ones when they differ."],
	"overlay/enabled": [true, TYPE_BOOL, PROPERTY_HINT_NONE, "", "Show the REC/PLAY overlay (never shown headless)."],
}


static func get_value(key: String) -> Variant:
	return ProjectSettings.get_setting(PREFIX + key, _default(key))


static func _default(key: String) -> Variant:
	var entry: Array = DEFAULTS[key]
	return PackedStringArray(entry[0]) if entry[1] == TYPE_PACKED_STRING_ARRAY else entry[0]


static func register_all() -> void:
	for key: String in DEFAULTS:
		var entry: Array = DEFAULTS[key]
		var name := PREFIX + key
		if not ProjectSettings.has_setting(name):
			ProjectSettings.set_setting(name, _default(key))
		ProjectSettings.set_initial_value(name, _default(key))
		ProjectSettings.add_property_info({"name": name, "type": entry[1], "hint": entry[2], "hint_string": entry[3]})
