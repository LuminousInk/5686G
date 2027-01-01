extends RefCounted
# Script time per frame, by script. Calls each live node's own frame methods
# again and times them. A measuring tool: it moves game time on, so quit after.
const TIMES := 120


static func measure(root: Node, name: String) -> void:
	var rows := {}
	for node in root.find_children("*","",true,false):
		var script = node.get_script()
		if not script or not node.can_process():
			continue
		for method in ["_process","_physics_process"]:
			if not node.has_method(method) or not (node.is_processing() if method=="_process" else node.is_physics_processing()):
				continue
			var key: String = str(script.resource_path).trim_prefix("res://")+" "+method
			var start := Time.get_ticks_usec()
			var worst := 0
			for i in TIMES:
				if not is_instance_valid(node):
					break
				var one := Time.get_ticks_usec()
				node.call(method,1./60.)
				worst = maxi(worst,Time.get_ticks_usec()-one)
			var each := float(Time.get_ticks_usec()-start)/TIMES
			var row: Array = rows.get(key,[0.,0,0])
			rows[key] = [row[0]+each,row[1]+1,maxi(row[2],worst)]
			if not is_instance_valid(node):
				break
	var keys := rows.keys()
	keys.sort_custom(func(a,b): return rows[a][0]>rows[b][0])
	var total := 0.
	for key in keys:
		total += rows[key][0]
	print("COST %s total %.0f us a frame over %d scripts" % [name,total,keys.size()])
	for key in keys.slice(0,22):
		print("COST %s %8.1f us  x%d  worst %d  %s" % [name,rows[key][0],rows[key][1],rows[key][2],key])
