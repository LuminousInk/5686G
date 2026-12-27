extends RefCounted

const Stock = preload("res://world/model_stock.gd")
const Lens = preload("res://ui/field_lens.gd")
const HELD := {5:"Ember",6:"Rattler",17:"Sundog",10:"Arcwell",8:"Zenith"}
var last_search := ""
var host
var query: LineEdit
var options: ItemList
var status: Label
var go: Button


func show_list(shell,slot: int) -> void:
	host = shell
	host.back = "models"
	host.heading("Local Models","FIND A MODEL",34)
	query = LineEdit.new()
	query.placeholder_text = "Search by name, number or place"
	query.clear_button_enabled = true
	query.text = last_search if slot>=0 else ""
	host.column.add_child(query)
	options = ItemList.new()
	options.allow_reselect = true
	options.fixed_column_width = 0
	options.auto_height = false
	options.add_theme_constant_override("line_separation",4)
	options.add_theme_constant_override("v_separation",10)
	options.add_theme_color_override("font_color",HudArt.INK)
	options.add_theme_color_override("font_selected_color",HudArt.GAUGE)
	host.column.add_child(options)
	status = Label.new()
	status.add_theme_color_override("font_color",HudArt.INK)
	host.column.add_child(status)
	host.entry("Visit model",open_selected)
	go = host.column.get_child(-1)
	host.entry("Return to view" if is_instance_valid(host.survey) else "Back",host.close_finder)
	query.text_changed.connect(search)
	query.text_submitted.connect(func(_text: String): open_selected())
	options.item_activated.connect(func(_i: int): open_selected())
	options.item_selected.connect(update)
	arrange()
	search(query.text,slot)
	if slot>=0 and options.item_count==0:
		query.text = ""
		search("",slot)
	query.grab_focus.call_deferred()
	query.select_all.call_deferred()


func arrange() -> void:
	var unit := clampf(minf(host.root.size.y/720.,host.root.size.x/760.),.7,2.4)
	options.custom_minimum_size = Vector2(0.,maxf(98.,minf(326.*unit,host.root.size.y-323.*unit)))
	options.ensure_current_is_visible.call_deferred()


# Accept both a short display name and the source title. A leading # selects
# an exact catalogue number, including for items named after a calibre.
static func plain(text: String) -> String:
	return text.to_lower().replace("’","").replace("'","").replace(".","").replace("-"," ")


func search(words: String,requested := -1) -> void:
	last_search = words
	var terms := plain(words.strip_edges()).split(" ",false)
	var pick := 0
	options.clear()
	for slot: int in Lens.ROWS.size():
		if not Stock.available(slot):
			continue
		var label := "%02d    %s"%[slot+1,Lens.title(slot)]
		var where := Lens.place(slot)
		var original := Lens.source_name(slot)
		var held := str(HELD.get(slot,""))
		var text := plain(" ".join([label,where,original,held]))
		var found := true
		for term: String in terms:
			if term.begins_with("#"):
				found = term=="#" or term=="#%d"%(slot+1) or term=="#%02d"%(slot+1)
			elif not text.contains(term) and not text.replace(" ","").contains(term):
				found = false
			if not found:
				break
		if not found:
			continue
		var index := options.add_item(label)
		options.set_item_metadata(index,slot)
		options.set_item_tooltip(index,original+"\n"+where)
		if requested==slot:
			pick = index
	go.disabled = options.item_count==0
	if go.disabled:
		status.text = "No matches in the installed collection"
		return
	options.select(pick)
	options.ensure_current_is_visible.call_deferred()
	update(pick)


func update(index: int) -> void:
	var slot: int = options.get_item_metadata(index)
	var where := Lens.place(slot)
	if HELD.has(slot):
		where += "   ·   "+str(HELD[slot])
	status.text = "%s    /    %d of %d"%[where,index+1,options.item_count]


func open_selected() -> void:
	var selected := options.get_selected_items()
	if not selected.is_empty():
		host.tour(-1,false,options.get_item_metadata(selected[0]))
