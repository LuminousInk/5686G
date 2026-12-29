extends RefCounted
## The .gddemo text format: line-based, diff-able, and easy to read or write by hand.
##
##   GDDEMO 1
##   @header {...json...}
##   <tick> +action [+action=0.5] [-action]   action edges (names are URI-encoded)
##   <tick> !{...json...}                      raw InputEvent (see event_codec.gd)
##   <tick> #free text                         marker
##   <tick> %1a2b3c4d                          watch checksum after the tick
##   <tick> >res://scene.tscn                  current scene changed
##   <tick> end                                last tick of the demo
##   ; comment
##
## Ticks count physics frames from 1. Everything listed for tick T is applied
## just before tick T runs.

const MAGIC := "GDDEMO"
const VERSION := 1

var header: Dictionary = {}
## tick -> Array of entries: {"k": "act"|"ev"|"mark"|"sync"|"scene", ...}
var ticks: Dictionary = {}
var end_tick: int = 0
var has_events: bool = false
var errors: PackedStringArray = []


static func header_line(h: Dictionary) -> String:
	return "@header " + JSON.stringify(h, "", false, true)


static func action_ops(changes: Dictionary) -> String:
	var parts := PackedStringArray()
	for a: StringName in changes:
		var s: float = changes[a]
		var n := String(a).uri_encode()
		if s <= 0.0:
			parts.append("-" + n)
		elif s >= 1.0:
			parts.append("+" + n)
		else:
			parts.append("+%s=%s" % [n, snappedf(s, 0.0001)])
	return " ".join(parts)


static func event_line(tick: int, d: Dictionary) -> String:
	return "%d !%s" % [tick, JSON.stringify(d, "", false, true)]


func load_file(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		errors.append("cannot open %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return false
	parse(f.get_as_text())
	return errors.is_empty()


func parse(text: String) -> void:
	var lines := text.split("\n")
	var lineno := 0
	var saw_magic := false
	for raw in lines:
		lineno += 1
		var line := raw.strip_edges()
		if line.is_empty() or line.begins_with(";"):
			continue
		if not saw_magic:
			if not line.begins_with(MAGIC):
				errors.append("line %d: missing '%s' magic" % [lineno, MAGIC])
				return
			saw_magic = true
			continue
		if line.begins_with("@header "):
			var h: Variant = JSON.parse_string(line.substr(8))
			if h is Dictionary:
				header = h
			else:
				errors.append("line %d: bad header json" % lineno)
			continue
		var sp := line.find(" ")
		var tick_text := line if sp < 0 else line.substr(0, sp)
		if not tick_text.is_valid_int():
			errors.append("line %d: expected a tick number" % lineno)
			continue
		var tick := tick_text.to_int()
		var rest := "" if sp < 0 else line.substr(sp + 1).strip_edges()
		end_tick = maxi(end_tick, tick)
		if rest == "end":
			continue
		if rest.begins_with("!"):
			var d: Variant = JSON.parse_string(rest.substr(1))
			if d is Dictionary:
				_add(tick, {"k": "ev", "ev": d})
				has_events = true
			else:
				errors.append("line %d: bad event json" % lineno)
		elif rest.begins_with("#"):
			_add(tick, {"k": "mark", "text": rest.substr(1).strip_edges()})
		elif rest.begins_with("%"):
			_add(tick, {"k": "sync", "hash": rest.substr(1).strip_edges()})
		elif rest.begins_with(">"):
			_add(tick, {"k": "scene", "path": rest.substr(1).strip_edges()})
		else:
			var ops := {}
			for tok in rest.split(" ", false):
				if tok.begins_with("-"):
					ops[StringName(tok.substr(1).uri_decode())] = 0.0
				elif tok.begins_with("+"):
					var body := tok.substr(1)
					var eq := body.find("=")
					var strength := 1.0
					if eq >= 0:
						strength = clampf(body.substr(eq + 1).to_float(), 0.0, 1.0)
						body = body.substr(0, eq)
					ops[StringName(body.uri_decode())] = strength
				else:
					errors.append("line %d: unknown token '%s'" % [lineno, tok])
			if not ops.is_empty():
				_add(tick, {"k": "act", "ops": ops})


func entries(tick: int) -> Array:
	return ticks.get(tick, [])


func _add(tick: int, entry: Dictionary) -> void:
	if not ticks.has(tick):
		ticks[tick] = []
	(ticks[tick] as Array).append(entry)
