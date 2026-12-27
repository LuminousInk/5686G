extends SceneTree
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var scene:Node=(load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var count:=0
	var max_px:=0
	var names:Dictionary={}
	for id in ["Ticket","Dealer"]:
		var actor:=scene.get_node(id)
		for instance in actor.find_children("*","MeshInstance3D",true,false):
			var mesh:=instance as MeshInstance3D
			if mesh.mesh==null: continue
			for i in mesh.mesh.get_surface_count():
				var mat:=mesh.get_active_material(i)
				if mat is StandardMaterial3D:
					for slot in [BaseMaterial3D.TEXTURE_ALBEDO,BaseMaterial3D.TEXTURE_NORMAL,BaseMaterial3D.TEXTURE_METALLIC,BaseMaterial3D.TEXTURE_ROUGHNESS]:
						var tex:Texture2D=mat.get_texture(slot)
						if tex!=null:
							count+=1
							max_px=maxi(max_px,maxi(tex.get_width(),tex.get_height()))
							names[tex.resource_path]=Vector2i(tex.get_width(),tex.get_height())
	print("ACTUAL_MOBILE_TEXTURE_RESULT count=",count," max_px=",max_px," maps=",names)
	quit(0 if count>=4 and max_px<=1024 else 1)
