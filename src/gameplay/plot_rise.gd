class_name PlotRise
extends RefCounted

# The parts of a new tier come down one after another, lowest first.
static func drop(parts: Array, fresh: int, seconds: float) -> void:
	var news := parts.filter(func(part): return int(part.get_meta("tier",fresh))==fresh)
	for n in news.size():
		var part: Node3D = news[n]
		var rest: Vector3 = part.position
		part.position = rest+Vector3.UP*1.4
		part.hide()
		var fall := part.create_tween()
		fall.tween_interval(seconds*n/maxi(1,news.size()))
		fall.tween_callback(part.show)
		fall.tween_property(part,"position",rest,.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
