extends RefCounted
## Mutate only temporary in-memory copies of a valid socket description.
const Fitting = preload("res://tests/mutant_lab/fitting.gd")
const Source = preload("res://tests/mutant_lab/heat_source.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
var rejected := 0


func check(fit: Fitting, path: String, pin: String) -> bool:
	var config := Take.read(path, pin)
	var original := Source.parse(fit, config)
	if original.is_empty():
		return false
	var socket: Dictionary = config.sockets[0]
	for key in config:
		var missing := config.duplicate(true)
		missing.erase(key)
		if not Source.parse(fit, missing).is_empty():
			return false
		rejected += 1
	var cases := {"format": "other", "kit": "0".repeat(64), "extra": 1, "sockets": null}
	for key in cases:
		var bad := config.duplicate(true)
		bad[key] = cases[key]
		if not Source.parse(fit, bad).is_empty():
			return false
		rejected += 1
	for value in [[], [socket, null], [socket, socket], [socket, socket, socket, socket]]:
		var bad := config.duplicate(true)
		bad.sockets = value
		if not Source.parse(fit, bad).is_empty():
			return false
		rejected += 1
	var invalid := {"role": [null, ""], "point": [null, [], [0, 0], [0, INF, 0], [3, 8, 0]],
		"phase": ["1", -1.0, NAN, 63], "radius": [false, 0.0, 0.5, INF],
		"height": [-1.0, 2.0, NAN], "kind": [null, "other"], "extra": [true]}
	for key in invalid:
		for value in invalid[key]:
			var bad := config.duplicate(true)
			bad.sockets[0][key] = value
			if not Source.parse(fit, bad).is_empty():
				return false
			rejected += 1
	for kind in Source.MODES:
		var variant := config.duplicate(true)
		variant.sockets = [socket.duplicate(true)]
		variant.sockets[0].kind = kind
		if Source.parse(fit, variant).size() != 1:
			return false
	return original == Source.parse(fit, config)
