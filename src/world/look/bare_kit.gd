@tool
extends EditorScenePostImport
# The kits are always drawn in a material of the look's own. The importer gives every piece a plain one as well; they are
# never seen, and making and freeing some fifty of them with each place is work for nothing, so they are left out.


func _post_import(scene: Node) -> Object:
	for piece: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		for i in piece.mesh.get_surface_count():
			piece.mesh.surface_set_material(i,null)
	return scene
