class_name PlotRows
extends RefCounted

# Checks saved plots before anything live changes, and names their fields.
static func valid(plots, rows) -> bool:
	if not rows is Array or rows.size()>plots.sites.size():
		return false
	# Saves from before the wall and powerhouse are shorter.
	while rows and rows.size()<plots.sites.size():
		rows.append([int(plots.plan.plots[rows.size()].size=="wall"),"",0,1])
	var seen := []
	for i in rows.size():
		var row = rows[i]
		if row is Array and row.size()==4 and row[1] is String and SaveManager.integer(row[0],0,1) and SaveManager.integer(row[2],0,3) and SaveManager.integer(row[3],0,1):
			row = {"clear":row[0]==1,"building":row[1],"tier":int(row[2]),"auto":row[3]==1}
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
