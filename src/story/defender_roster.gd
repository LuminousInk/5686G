extends RefCounted
# Opt-in canonical gameplay bridge. Raid-only friendly HP, never persistent.
# Existing Brain.harm is the sole incoming damage authority; Person.stand
# retains the existing hostile receiver and presentation behavior.
# The existing native friend fixture already uses 60HP; review balance only.
const DEFENDER_HP:=60
var game
var members:Dictionary={}
var connected:=false


func setup(session)->void:
 game=session
 Squad.struck.connect(on_struck)
 connected=true


func eligible(body:Person)->bool:
 return is_instance_valid(body) and body.is_inside_tree() and body.hiding and not body.walking and not body.busy and body.spec.has("raid") and body.post().get("clip","")=="aim"


func update(active:bool,armed:bool,people:Array)->void:
 if not active or not armed:
  clear()
  return
 for body in members.keys():
  if not is_instance_valid(body) or not people.has(body):
   restore(body)
   continue
  # A downed member remains recorded until the raid ends, never re-registered.
  if not members[body].terminal and not eligible(body):
   restore(body)
 for body in people:
  if not body is Person or members.has(body) or not eligible(body):
   continue
  # Do not steal other systems' explicit existing registrations or HP metadata.
  if game.allies.has(body) or game.targets.has(body) or body.has_meta("hp") or body.collision_layer==0:
   continue
  members[body]={"layer":body.collision_layer,"physics":body.is_physics_processing(),"terminal":false}
  body.set_meta("hp",DEFENDER_HP)
  game.allies.append(body)


func on_struck(body:Node3D,_amount:int)->void:
 # The signal is global; only this Session's exact registered Person is ours.
 var person:=body as Person
 if person==null or not members.has(person) or members[person].terminal or int(person.get_meta("hp",0))>0:
  return
 members[person].terminal=true
 game.allies.erase(person)
 # Stale already-committed hostile intent cannot hurt this Person again.
 # There is deliberately no permanent death, reward, save data or invented fall.
 person.remove_meta("hp")
 person.set_physics_process(false)
 person.collision_layer=0
 if is_instance_valid(person.flash):
  person.flash.hide()


func restore(body)->void:
 if not members.has(body):
  return
 var row:Dictionary=members[body]
 members.erase(body)
 if is_instance_valid(game):
  game.allies.erase(body)
 if not is_instance_valid(body):
  return
 if body.has_meta("hp"):
  body.remove_meta("hp")
 body.collision_layer=int(row.layer)
 body.set_physics_process(bool(row.physics))


func clear()->void:
 for body in members.keys():
  restore(body)


func close()->void:
 if connected and Squad.struck.is_connected(on_struck):
  Squad.struck.disconnect(on_struck)
 connected=false
 clear()

