extends RefCounted

# Optional exact owner media; no public movie, placeholder, or substitute.
const PATH := "res://owner_preview/intro/afterworld-lone-star-director-cut.ogv"
const SIZE := 43056343
const SHA := "8333ff95183e5479d30703acb966703f558293752f0019590f7da4b1b58742fd"
# The following medical scene and Ticket's actual report explain the missing
# crew. The card bridges the exact existing cinematic without spoiling Inez.
const CARD := "Mutants struck the convoy at the bridge. You and six others escaped into a sandstorm. You awake at the Brazos Boneyard."
const CARD_HEADING := "AFTER THE AMBUSH"
var backdrop: ColorRect
var player: VideoStreamPlayer
var title: Label
var heading: Label
var on_finished: Callable

static func requested() -> bool:
	return OS.has_feature("owner_convoy_intro") or OS.get_environment("LONESTAR_CONVOY_INTRO")=="1"


static func refusal() -> String:
	if not FileAccess.file_exists(PATH):
		return "The requested convoy cinematic is missing. New game was not started."
	var file := FileAccess.open(PATH,FileAccess.READ)
	if not file or file.get_length()!=SIZE:
		return "The requested convoy cinematic is incomplete. New game was not started."
	file.close()
	if FileAccess.get_sha256(PATH)!=SHA:
		return "The requested convoy cinematic does not match the approved version. New game was not started."
	if not ResourceLoader.exists(PATH,"VideoStreamTheora"):
		return "The requested convoy cinematic cannot be loaded. New game was not started."
	return ""


# Shared state transitions: the finished signal or ordinary Skip leads to the
# same card exactly once. Continue then returns to the original medical scene.
static func next_phase(current: String, action: String) -> String:
	if current=="convoy_movie" and action in ["advance","finished"]:
		return "convoy_card"
	if current=="convoy_card" and action=="advance":
		return "treatment"
	return current


func open(layer: CanvasLayer, above: Control, finished: Callable) -> bool:
	if not refusal().is_empty():
		return false
	var stream := ResourceLoader.load(PATH,"VideoStreamTheora") as VideoStreamTheora
	if not stream:
		return false
	backdrop = ColorRect.new()
	backdrop.color = Color.BLACK
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(backdrop)
	layer.move_child(backdrop,above.get_index())
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	player = VideoStreamPlayer.new()
	player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player.expand = true
	player.stream = stream
	backdrop.add_child(player)
	# Aspect-fit the actual 16:9 media rather than distorting it.
	player.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.resized.connect(_fit)
	_fit()
	on_finished = finished
	player.finished.connect(on_finished)
	player.play()
	if not player.is_playing():
		close()
		return false
	return true


func _fit() -> void:
	if not is_instance_valid(player):
		return
	var area := backdrop.size
	var fit := minf(area.x/960.,area.y/540.)*Vector2(960.,540.)
	player.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	player.size = fit
	player.position = (area-fit)*.5
	_fit_card()


func _fit_card() -> void:
	if not is_instance_valid(backdrop) or not is_instance_valid(title) or not is_instance_valid(heading):
		return
	var scale := minf(backdrop.size.x/915.0,backdrop.size.y/412.0)
	heading.add_theme_font_size_override("font_size",clampi(roundi(22.0*scale),14,36))
	title.add_theme_font_size_override("font_size",clampi(roundi(27.0*scale),16,42))


func card() -> void:
	if not is_instance_valid(backdrop):
		return
	if is_instance_valid(player):
		player.stop()
		player.hide()
	heading = Label.new()
	heading.text = CARD_HEADING
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_theme_color_override("font_color",Color(0.85,0.70,0.42))
	backdrop.add_child(heading)
	heading.anchor_left = .12
	heading.anchor_right = .88
	heading.anchor_top = .12
	heading.anchor_bottom = .24
	title = Label.new()
	title.text = CARD
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(title)
	title.anchor_left = .1
	title.anchor_right = .9
	title.anchor_top = .27
	title.anchor_bottom = .72
	_fit_card()


func park(paused: bool) -> void:
	if is_instance_valid(player):
		player.paused = paused


func close() -> void:
	if is_instance_valid(player):
		if player.finished.is_connected(on_finished):
			player.finished.disconnect(on_finished)
		player.stop()
	on_finished = Callable()
	if is_instance_valid(backdrop):
		backdrop.hide()
		backdrop.queue_free()
	backdrop = null
	player = null
	title = null
	heading = null
