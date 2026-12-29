extends RefCounted
## Converts InputEvents to and from small JSON-friendly dictionaries.
## Unsupported event types encode to an empty Dictionary and are skipped.

const MOD_SHIFT := 1
const MOD_CTRL := 2
const MOD_ALT := 4
const MOD_META := 8


static func encode(ev: InputEvent) -> Dictionary:
	var d := {}
	if ev is InputEventKey:
		var k := ev as InputEventKey
		var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		d = {"t": "key", "n": OS.get_keycode_string(code), "pk": k.physical_keycode, "k": k.keycode,
			"kl": k.key_label, "u": k.unicode, "p": int(k.pressed)}
		if k.echo:
			d["e"] = 1
		var loc: Variant = k.get("location")
		if loc != null and int(loc) != 0:
			d["loc"] = int(loc)
	elif ev is InputEventMouseButton:
		var b := ev as InputEventMouseButton
		d = {"t": "mb", "b": b.button_index, "p": int(b.pressed), "x": b.position.x, "y": b.position.y,
			"gx": b.global_position.x, "gy": b.global_position.y, "bm": b.button_mask}
		if b.double_click:
			d["dc"] = 1
		if b.factor != 1.0:
			d["f"] = b.factor
	elif ev is InputEventMouseMotion:
		var m := ev as InputEventMouseMotion
		d = {"t": "mm", "x": m.position.x, "y": m.position.y, "gx": m.global_position.x, "gy": m.global_position.y,
			"rx": m.relative.x, "ry": m.relative.y, "vx": m.velocity.x, "vy": m.velocity.y, "bm": m.button_mask}
		if m.pressure != 0.0:
			d["pr"] = m.pressure
	elif ev is InputEventJoypadButton:
		var j := ev as InputEventJoypadButton
		d = {"t": "jb", "b": j.button_index, "p": int(j.pressed)}
		if j.pressure != 0.0:
			d["pr"] = j.pressure
	elif ev is InputEventJoypadMotion:
		var a := ev as InputEventJoypadMotion
		d = {"t": "ja", "a": a.axis, "v": a.axis_value}
	elif ev is InputEventScreenTouch:
		var t := ev as InputEventScreenTouch
		d = {"t": "st", "i": t.index, "p": int(t.pressed), "x": t.position.x, "y": t.position.y}
		if t.double_tap:
			d["dc"] = 1
	elif ev is InputEventScreenDrag:
		var s := ev as InputEventScreenDrag
		d = {"t": "sd", "i": s.index, "x": s.position.x, "y": s.position.y, "rx": s.relative.x, "ry": s.relative.y}
	elif ev is InputEventAction:
		var ac := ev as InputEventAction
		d = {"t": "act", "a": String(ac.action), "p": int(ac.pressed), "s": ac.strength}
	if d.is_empty():
		return d
	if ev is InputEventWithModifiers:
		var w := ev as InputEventWithModifiers
		var mods := (MOD_SHIFT if w.shift_pressed else 0) | (MOD_CTRL if w.ctrl_pressed else 0) \
			| (MOD_ALT if w.alt_pressed else 0) | (MOD_META if w.meta_pressed else 0)
		if mods != 0:
			d["m"] = mods
	if ev.device != 0:
		d["dev"] = ev.device
	return d


static func decode(d: Dictionary) -> InputEvent:
	var ev: InputEvent = null
	match String(d.get("t", "")):
		"key":
			var k := InputEventKey.new()
			k.physical_keycode = int(d.get("pk", 0)) as Key
			k.keycode = int(d.get("k", 0)) as Key
			k.key_label = int(d.get("kl", 0)) as Key
			k.unicode = int(d.get("u", 0))
			k.pressed = int(d.get("p", 0)) != 0
			k.echo = int(d.get("e", 0)) != 0
			if d.has("loc") and "location" in k:
				k.set("location", int(d["loc"]))
			ev = k
		"mb":
			var b := InputEventMouseButton.new()
			b.button_index = int(d.get("b", 1)) as MouseButton
			b.pressed = int(d.get("p", 0)) != 0
			b.position = Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
			b.global_position = Vector2(float(d.get("gx", 0.0)), float(d.get("gy", 0.0)))
			b.button_mask = int(d.get("bm", 0)) as MouseButtonMask
			b.double_click = int(d.get("dc", 0)) != 0
			b.factor = float(d.get("f", 1.0))
			ev = b
		"mm":
			var m := InputEventMouseMotion.new()
			m.position = Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
			m.global_position = Vector2(float(d.get("gx", 0.0)), float(d.get("gy", 0.0)))
			m.relative = Vector2(float(d.get("rx", 0.0)), float(d.get("ry", 0.0)))
			m.velocity = Vector2(float(d.get("vx", 0.0)), float(d.get("vy", 0.0)))
			m.button_mask = int(d.get("bm", 0)) as MouseButtonMask
			m.pressure = float(d.get("pr", 0.0))
			ev = m
		"jb":
			var j := InputEventJoypadButton.new()
			j.button_index = int(d.get("b", 0)) as JoyButton
			j.pressed = int(d.get("p", 0)) != 0
			j.pressure = float(d.get("pr", 0.0))
			ev = j
		"ja":
			var a := InputEventJoypadMotion.new()
			a.axis = int(d.get("a", 0)) as JoyAxis
			a.axis_value = float(d.get("v", 0.0))
			ev = a
		"st":
			var t := InputEventScreenTouch.new()
			t.index = int(d.get("i", 0))
			t.pressed = int(d.get("p", 0)) != 0
			t.position = Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
			t.double_tap = int(d.get("dc", 0)) != 0
			ev = t
		"sd":
			var s := InputEventScreenDrag.new()
			s.index = int(d.get("i", 0))
			s.position = Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
			s.relative = Vector2(float(d.get("rx", 0.0)), float(d.get("ry", 0.0)))
			ev = s
		"act":
			var ac := InputEventAction.new()
			ac.action = StringName(d.get("a", ""))
			ac.pressed = int(d.get("p", 0)) != 0
			ac.strength = float(d.get("s", 1.0))
			ev = ac
		_:
			return null
	if ev is InputEventWithModifiers:
		var w := ev as InputEventWithModifiers
		var mods := int(d.get("m", 0))
		w.shift_pressed = mods & MOD_SHIFT != 0
		w.ctrl_pressed = mods & MOD_CTRL != 0
		w.alt_pressed = mods & MOD_ALT != 0
		w.meta_pressed = mods & MOD_META != 0
	ev.device = int(d.get("dev", 0))
	return ev
