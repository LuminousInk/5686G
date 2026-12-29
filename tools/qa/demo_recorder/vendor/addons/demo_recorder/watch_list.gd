extends RefCounted
## Per-tick state probes. Spec: "label = target :: expression".
##   target: /root/Abs/Path | Path/Relative/To/CurrentScene | group:name | scene
##   expression: any Godot Expression evaluated on the target node,
##               e.g. "global_position", "velocity.x", "get('Speed')", "is_on_floor()"
## A missing node yields "" and a failed expression yields "!err".

var labels := PackedStringArray()
var _watches: Array[Dictionary] = []


func is_empty() -> bool:
	return _watches.is_empty()


func specs() -> PackedStringArray:
	var out := PackedStringArray()
	for w in _watches:
		out.append("%s = %s :: %s" % [w.label, w.target, w.src])
	return out


## Returns "" on success or an error message.
func add_spec(spec: String) -> String:
	spec = spec.strip_edges()
	if spec.is_empty() or spec.begins_with(";"):
		return ""
	var sep := spec.find("::")
	if sep < 0:
		return "watch '%s': expected 'label = target :: expression'" % spec
	var left := spec.substr(0, sep).strip_edges()
	var expr_text := spec.substr(sep + 2).strip_edges()
	var eq := left.find("=")
	var label := left.substr(0, eq).strip_edges() if eq >= 0 else ""
	var target := left.substr(eq + 1).strip_edges() if eq >= 0 else left
	if label.is_empty():
		label = expr_text
	return add(label, target, expr_text)


func add(label: String, target: String, expr_text: String) -> String:
	var e := Expression.new()
	if e.parse(expr_text) != OK:
		return "watch '%s': %s" % [label, e.get_error_text()]
	_watches.append({"label": label, "target": target, "src": expr_text, "expr": e})
	labels.append(label)
	return ""


func sample(tree: SceneTree) -> PackedStringArray:
	var out := PackedStringArray()
	for w in _watches:
		var node := _resolve(tree, w.target)
		if node == null:
			out.append("")
			continue
		var e: Expression = w.expr
		var v: Variant = e.execute([], node, false)
		out.append("!err" if e.has_execute_failed() else format_value(v))
	return out


static func checksum(values: PackedStringArray) -> String:
	return "%08x" % ("\u001f".join(values).hash() & 0xffffffff)


static func format_value(v: Variant) -> String:
	match typeof(v):
		TYPE_NIL:
			return "null"
		TYPE_FLOAT:
			return String.num(v, 6)
		TYPE_VECTOR2, TYPE_VECTOR2I:
			return "%s;%s" % [String.num(v.x, 6), String.num(v.y, 6)]
		TYPE_VECTOR3, TYPE_VECTOR3I:
			return "%s;%s;%s" % [String.num(v.x, 6), String.num(v.y, 6), String.num(v.z, 6)]
		TYPE_OBJECT:
			return "null" if v == null else str(v.get_class())
	return str(v)


static func _resolve(tree: SceneTree, target: String) -> Node:
	if target.is_empty() or target == "scene":
		return tree.current_scene
	if target.begins_with("group:"):
		return tree.get_first_node_in_group(target.substr(6))
	if target.begins_with("/"):
		return tree.root.get_node_or_null(NodePath(target))
	if tree.current_scene == null:
		return null
	return tree.current_scene.get_node_or_null(NodePath(target))
