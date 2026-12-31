extends SceneTree
# Source-only atlas label witness using actual authored region catalog. No world,
# private assets, save writes, synthetic destination coordinates or screenshots.
const Atlas=preload("res://world/texas_map.gd")
const Content=preload("res://content_path.gd")
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->bool:
 print("NORTH_ATLAS ","PASS " if ok else "FAIL ",label)
 return ok
func run()->void:
 var data=JSON.parse_string(FileAccess.get_file_as_string(Content.file("zones/sector_index.json")))
 var catalog:Dictionary={}
 for row:Dictionary in data.sectors:catalog[row.id]=row
 var ids=["trinity_wash","tin_wing","abbott","rinse"]
 var atlas:=Atlas.new()
 atlas.size=Vector2(720,1280)
 var world_plan=JSON.parse_string(FileAccess.get_file_as_string(Content.file("zones/i35_corridor.json")))
 var origin:=Vector3(-world_plan.yard_origin[0],0,-world_plan.yard_origin[1])
 atlas.world={"position":origin,"sectors":{"catalog":catalog},"game":{"progress":{"beacons":[]}}}
 atlas.zoom=12.
 for id:String in ids:
  if not check(catalog.has(id),"authored sector exists: "+id):atlas.free();quit(2);return
  var row:Dictionary=catalog[id]
  atlas.center=Vector2(row.xz[0]-origin.x,row.xz[1]-origin.z)
  if not check(atlas.discovered_labels().all(func(x):return x[1]!=row.title),"undiscovered remains hidden: "+id):atlas.free();quit(2);return
  atlas.world.game.progress.beacons.append(id)
  if not check(atlas.discovered_labels().any(func(x):return x[0].is_equal_approx(atlas.size*.5) and x[1]==row.title),"exact title appears at actual authored beacon: "+id):atlas.free();quit(2);return
  if not check(atlas.nearest_beacon(atlas.marker(id))==id,"existing travel selection resolves same beacon: "+id):atlas.free();quit(2);return
 # The production _draw() consumes this exact layout at each viewport size.
 # Overlapping geographic labels lose to known campaign titles, not vice versa.
 for viewport:Vector2 in [Vector2(720,1280),Vector2(1600,900)]:
  atlas.size=viewport
  for id:String in ids:
   var row:Dictionary=catalog[id]
   atlas.center=Vector2(row.xz[0]-origin.x,row.xz[1]-origin.z)
   var beacon_rows:=atlas.discovered_labels()
   var duplicate:Array=[atlas.marker(id),"Geographical label",Color.WHITE]
   var layout:=atlas.label_layout(beacon_rows+[duplicate])
   if not check(layout.any(func(x):return x[1]==row.title) and layout.all(func(x):return x[1]!="Geographical label"),"actual draw priority at "+str(viewport)+" for "+id):atlas.free();quit(2);return
   for i in layout.size():
    if not check(Rect2(Vector2.ZERO,viewport).encloses(layout[i][3]),"current known label within viewport"):atlas.free();quit(2);return
    for j in range(i+1,layout.size()):
     if not check(not layout[i][3].intersects(layout[j][3]),"actual draw rectangles do not overlap"):atlas.free();quit(2);return
 # True simultaneous nearby northern sites, at normal map zoom, using the
 # actual authored Tin Wing / Rinse coordinates rather than mock anchors.
 atlas.zoom=8.
 var a:Dictionary=catalog.tin_wing
 var b:Dictionary=catalog.rinse
 atlas.center=Vector2((a.xz[0]+b.xz[0])*.5-origin.x,(a.xz[1]+b.xz[1])*.5-origin.z)
 for viewport:Vector2 in [Vector2(1280,720),Vector2(1600,900)]:
  atlas.size=viewport
  var pair:=atlas.label_layout(atlas.discovered_labels())
  var wanted:=pair.filter(func(x):return x[1] in [a.title,b.title])
  if not check(wanted.size()==2 and not wanted[0][3].intersects(wanted[1][3]),"both real nearby titles fit without overlap on "+str(viewport)):atlas.free();quit(2);return
  if not check(Rect2(Vector2.ZERO,viewport).encloses(wanted[0][3]) and Rect2(Vector2.ZERO,viewport).encloses(wanted[1][3]),"both real nearby labels remain in physical viewport"):atlas.free();quit(2);return
 # Pan the actual authored Tin Wing beacon to near each real viewport edge.
 # The marker location is unchanged; only the camera centre moves. Check
 # both measured text ink and the actual left alternative when right clips.
 atlas.zoom=12.
 for viewport:Vector2 in [Vector2(720,1280),Vector2(1280,720),Vector2(1600,900)]:
  atlas.size=viewport
  var actual:=Vector2(a.xz[0]-origin.x,a.xz[1]-origin.z)
  for target:Vector2 in [Vector2(viewport.x-3.,4.),Vector2(4.,4.),Vector2(viewport.x-3.,viewport.y-3.),Vector2(4.,viewport.y-3.)]:
   atlas.center=actual-(target-viewport*.5)/atlas.ratio()
   var mark:=atlas.marker("tin_wing")
   var rows:=atlas.label_layout(atlas.discovered_labels()).filter(func(x):return x[1]==a.title)
   if not check(rows.size()==1 and mark.distance_to(target)<.01 and Rect2(Vector2.ZERO,viewport).encloses(rows[0][3]),"actual measured edge title fits: "+str(viewport)+" "+str(target)):atlas.free();quit(2);return
   if target.x>viewport.x*.5 and not check(rows[0][3].end.x<mark.x,"right edge selects genuine left placement"):atlas.free();quit(2);return
  atlas.center=actual
  atlas.size=Vector2(40,40)
  if not check(atlas.label_layout(atlas.discovered_labels()).is_empty(),"impossibly narrow viewport suppresses only unfit title"):atlas.free();quit(2);return
 atlas.zoom=1.
 if not check(atlas.discovered_labels().is_empty(),"world overview stays uncluttered"):atlas.free();quit(2);return
 atlas.zoom=12.
 atlas.center=Vector2(0,100000.)
 if not check(atlas.discovered_labels().is_empty(),"offscreen discovered beacons add no labels"):atlas.free();quit(2);return
 atlas.free()
 print("NORTH_DISCOVERED_ATLAS_LABELS_PASS")
 quit(0)
