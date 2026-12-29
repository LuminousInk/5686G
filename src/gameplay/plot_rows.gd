class_name PlotRows
extends RefCounted

# Growth, crew and condition travel inside the building's own field, "mess_hall:42:nettie+settler_1:100", so a row keeps the four
# fields older saves have. A bare name is an old row.
static func pack(site: Dictionary) -> Array:
	var words: String = site.building
	var whole := roundi(site.condition*100)
	if site.crew or int(site.growth) or whole<100:
		words += ":%d:%s:%d" % [int(site.growth),"+".join(site.crew),whole]
	return [int(site.clear),words,int(site.tier),int(site.auto)]


static func unpack(words: String, row: Dictionary) -> bool:
	var parts := words.split(":")
	row.building = parts[0]
	row.crew = []
	row.growth = 0.0
	row.condition = 1.0
	if parts.size()==1:
		return true
	if parts.size()!=4 or not [parts[1],parts[3]].all(func(n): return n.is_valid_int() and SaveManager.integer(int(n),0,100)):
		return false
	row.growth = float(parts[1])
	row.condition = float(parts[3])/100
	row.crew = Array(parts[2].split("+",false))
	return row.crew.size()<=3 and row.crew.all(func(id): return id.is_valid_identifier() and row.crew.count(id)==1)


# Checks saved plots before anything live changes, and names their fields.
static func valid(plots, rows) -> bool:
	if not rows is Array or rows.size()>plots.sites.size():
		return false
	# Saves from before the wall and powerhouse are shorter.
	while rows and rows.size()<plots.sites.size():
		rows.append([int(plots.plan.plots[rows.size()].size=="wall"),"",0,1])
	var seen := []
	var hands := []
	for i in rows.size():
		var row = rows[i]
		if row is Array and row.size()==4 and row[1] is String and SaveManager.integer(row[0],0,1) and SaveManager.integer(row[2],0,3) and SaveManager.integer(row[3],0,1):
			var site := {"clear":row[0]==1,"building":"","tier":int(row[2]),"auto":row[3]==1}
			if not unpack(row[1],site) or site.crew.any(hands.has):
				return false
			hands.append_array(site.crew)
			row = site
			rows[i] = row
		else:
			return false
		if row.building=="":
			if row.tier!=0:
				return false
			continue
		if not plots.catalog.has(row.building) or not row.clear or row.tier<1 or plots.catalog[row.building].size!=plots.plan.plots[i].size:
			return false
		var spec: Dictionary = plots.catalog[row.building]
		for other in seen:
			if (other.id==spec.id and spec.size in ["large","major"]) or plots.plan.factions[spec.faction].rival==other.faction or plots.plan.factions[other.faction].rival==spec.faction:
				return false
		seen.append(spec)
	return true
