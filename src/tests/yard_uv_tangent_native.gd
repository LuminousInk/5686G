extends SceneTree
# Tracked-only canonical main scene, optional generic terrain tangent source.
# Run with an isolated test user data directory, not a private campaign or art.
const Correct=preload("res://world/yard_uv_tangents.gd")
func _initialize()->void:run.call_deferred()
func hold(s:String)->void:
 push_error("YARD_UV_TANGENT_TRACKED_HOLD "+s);quit(2)
func run()->void:
 OS.set_environment("LONESTAR_YARD_UV_TANGENTS","1")
 var scene:=load("res://main.tscn") as PackedScene
 if not scene:hold("canonical scene");return
 var zone:=scene.instantiate() as Node3D
 root.add_child(zone)
 for i in 15:await physics_frame
 var body:=zone.get_node_or_null("Bluffs") as StaticBody3D
 if not body:hold("authored Bluffs");return
 var view:=body.get_node_or_null("Mesh") as MeshInstance3D
 var col:=body.get_node_or_null("Collider") as CollisionShape3D
 if not view or not view.mesh is ArrayMesh or not col or not col.shape is ConcavePolygonShape3D:hold("native earthwork mesh and collider");return
 var mesh:=view.mesh as ArrayMesh
 if not mesh.get_faces().size()>0 or mesh.lightmap_size_hint!=Vector2i(256,256) or mesh.get_faces()!=col.shape.get_faces():hold("exact source faces and UV2 hint");return
 var e=mesh.get_meta("yard_uv_tangent_evidence",{})
 if not e is Dictionary or e.is_empty():hold("optional correction did not activate or failed closed");return
 var b:=Correct.basis(mesh)
 if b!=e.corrected or Correct.fingerprint(mesh)!=e.unchanged_attributes or e.new_tangent_sha==e.old_tangent_sha:
  hold("exact runtime source array baseline parity");return
 if b.corners!=mesh.get_faces().size() or b.min_u<=.9 or b.min_v<=.9 or b.max_orth>.001 or b.max_len>.001:hold("UV-derived tangent basis in Godot native sign convention");return
 var old_face_hash:=Correct.digest(col.shape.get_faces())
 var old_collider_id:=col.shape.get_instance_id()
 var old_mesh_id:=mesh.get_instance_id()
 var mat:=view.material_override as StandardMaterial3D
 if not mat or not mat.normal_enabled or not mat.albedo_texture or not mat.normal_texture:hold("existing soil material");return
 for i in 12:await physics_frame
 if view.mesh.get_instance_id()!=old_mesh_id or col.shape.get_instance_id()!=old_collider_id or Correct.digest(col.shape.get_faces())!=old_face_hash or mesh.get_faces()!=col.shape.get_faces() or Correct.fingerprint(mesh)!=e.unchanged_attributes:hold("runtime exact source/collider stability");return
 print("YARD_UV_TANGENT_TRACKED_PASS vertices=",b.vertices," triangles=",b.corners/3," actual_basis=",b," exact_non_tangent_arrays=true exact_collision_faces=true visual_acceptance_pending=true")
 zone.queue_free()
 await process_frame
 quit(0)
