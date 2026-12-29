extends RefCounted
# Explicit owner-local opt-in only. No asset IDs, public origin, store or network access.
# The operator must separately establish source rights, fit and role appropriateness.
const SCHEMA="private_person_authored_roles_v1"
const BUNDLED_PATH="res://owner_preview/person_manifest.json"
const KEYS=["file","sha256","bytes","bones","meshes","vertices","triangles","roles","offset","scale"]
var directory:=""
var rows:Dictionary={}
var bundled:=false
func load_owner_file(path:String)->bool:
 if not path.is_absolute_path() or path.begins_with("res://") or path.begins_with("user://"):return false
 return _read_manifest(path,false)
func load_bundled_preview()->bool:
 if not OS.has_feature("owner_preview"):return false
 return _read_manifest(BUNDLED_PATH,true)
func _read_manifest(path:String,from_bundle:bool)->bool:
 if from_bundle and path!=BUNDLED_PATH:return false
 if not FileAccess.file_exists(path):return false
 var f:=FileAccess.open(path,FileAccess.READ)
 if not f or f.get_length()>65536:return false
 var data=JSON.parse_string(f.get_as_text())
 if not data is Dictionary or data.get("schema")!=SCHEMA or not data.get("people") is Dictionary:return false
 directory=path.get_base_dir();rows=data.people;bundled=from_bundle
 return true
func embedded_glb(path:String,expected:int)->bool:
 var f:=FileAccess.open(path,FileAccess.READ)
 if not f or f.get_length()!=expected or expected<20 or expected>67108864:return false
 if f.get_32()!=0x46546c67 or f.get_32()!=2 or f.get_32()!=expected:return false
 var size:=f.get_32()
 if f.get_32()!=0x4e4f534a or size<2 or size>expected-20:return false
 var data=JSON.parse_string(f.get_buffer(size).get_string_from_utf8())
 if not data is Dictionary:return false
 for row in data.get("buffers",[])+data.get("images",[]):
  if not row is Dictionary or row.has("uri"):return false
 return true
func source_geometry(model:Node3D,row:Dictionary)->bool:
 var rigs:=model.find_children("*","Skeleton3D",true,false)
 var meshes:=model.find_children("*","MeshInstance3D",true,false)
 if rigs.size()!=1 or rigs[0].get_bone_count()!=int(row.bones) or meshes.size()!=int(row.meshes):return false
 var n:=0;var t:=0
 for m:MeshInstance3D in meshes:
  if not m.mesh is ArrayMesh or m.skin==null or m.get_node_or_null(m.skeleton)!=rigs[0]:return false
  for si in m.mesh.get_surface_count():
   if m.mesh.surface_get_primitive_type(si)!=Mesh.PRIMITIVE_TRIANGLES:return false
   var a:Array=m.mesh.surface_get_arrays(si)
   var pos:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
   var ids:PackedInt32Array=a[Mesh.ARRAY_INDEX]
   n+=pos.size();t+=int((ids.size() if not ids.is_empty() else pos.size())/3)
 return n==int(row.vertices) and t==int(row.triangles)
func mount(body:Person)->bool:
 if body==null or not rows.has(body.spec.id) or is_instance_valid(body.authored_presentation):return false
 var row=rows[body.spec.id]
 if not row is Dictionary or row.size()!=KEYS.size():return false
 for key in KEYS:
  if not row.has(key):return false
 if not row.file is String or row.file.get_file()!=row.file or not row.file.ends_with(".bin" if bundled else ".glb") or row.file.contains("\\") or not row.sha256 is String or row.sha256.length()!=64:return false
 if not row.roles is Dictionary or not row.offset is Array or row.offset.size()!=3:return false
 for k in ["bytes","bones","meshes","vertices","triangles","scale"]:
  if not row[k] is float and not row[k] is int:return false
 for value in row.offset:
  if not value is float and not value is int:return false
 var offset:=Vector3(row.offset[0],row.offset[1],row.offset[2]);var scale_factor:=float(row.scale)
 if not offset.is_finite() or not is_finite(scale_factor) or scale_factor<=0.:return false
 var path:=directory.path_join(row.file)
 if not embedded_glb(path,int(row.bytes)) or FileAccess.get_sha256(path)!=row.sha256:return false
 var doc:=GLTFDocument.new();var state:=GLTFState.new()
 # Exported raw source uses a non-imported .bin container; exact GLB magic/URI
 # checks above and native buffer import preserve the provided original bytes.
 if bundled:
  var bytes:=FileAccess.get_file_as_bytes(path)
  if doc.append_from_buffer(bytes,"",state,64)!=OK:return false
 elif doc.append_from_file(path,state,64)!=OK:return false
 var model:=doc.generate_scene(state,120.,false,false) as Node3D
 if not model:return false
 if not source_geometry(model,row) or not body.install_authored_presentation(model,row.roles,offset,scale_factor):
  model.free();return false
 return true
