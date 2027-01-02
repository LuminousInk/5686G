import pathlib,sys,json,hashlib,re
out=pathlib.Path(sys.argv[1]);case=sys.argv[2];assert case=='clinic'
assert not sys.flags.optimize
l=(out/'native.log').read_text().splitlines()
def exactly(s):assert l.count(s)==1,s
for kind in ('parser','native'):
 lines=(out/(kind+'.log')).read_text().splitlines()
 assert (out/(kind+'.exit')).read_text().strip()=='0'
 taa='WARNING: TAA is only available when using the Forward+ renderer.'
 assert lines.count(taa)<=1
 for i,line in enumerate(lines):
  if line==taa:assert i+1<len(lines) and lines[i+1].strip()=='at: viewport_set_use_taa (servers/rendering/renderer_viewport.cpp:1416)'
  assert not re.search(r'ERROR:|WARNING:|Script Error|Parse Error|SCRIPT ERROR|FATAL:|FAIL |HOLD|[Ff]ailed to (?:import|export|load|save)|[Aa]borted',line) or line==taa,line
for label in ('public fallback exact eighteen authored Town lots','public all eighteen actual solid boxes and fallback meshes match source','public actual lot_3 and lot_11 define authored 2.7m alley','public actual corridor active and alley lots still alive','public actual physics rays contact both exact lot boxes'):
 exactly('INEZ PASS '+label)
exactly('PUBLIC_TEMPLE_FALLBACK_ACTUAL_RESULT lots=18 solid_boxes=18 exact_alley_width=2.7 live_ray_contacts=2')
assert sum(x.startswith('PUBLIC_TEMPLE_ALLEY_BOX_BOUNDS ') for x in l)==1
assert sum(x.startswith('PUBLIC_TEMPLE_ALLEY_BOX_RAYS ') for x in l)==1
# Exact R005 source fixture adds every observed physics-frame real capsule
# query against the 18 Town bodies, plus controlled real inside-origin sight.
exactly('INEZ PASS actual living four ghoul capsules traversed every observed frame without Town wall overlaps')
exactly('INEZ PASS actual natural unobstructed ghoul eye still sees player')
exterior=[x for x in l if x.startswith('TEMPLE_TRIAGE_EXTERIOR_SIGHT_ACTUAL ')]
assert len(exterior)==1 and 'independent_player_hit=true actual_senses_clear=true' in exterior[0]
exactly('INEZ PASS controlled sight origin lies strictly within actual authored wall box')
exactly('INEZ PASS actual old default ray incorrectly reveals the ordinary player from inside wall')
exactly('INEZ PASS actual scoped live ghoul Senses rejects the same inside-origin wall ray')
strict_labels=[x for x in l if x.startswith('INEZ PASS actual independent inside-origin ray blocks at exact lot11 collider ')]
assert len(strict_labels)==2 and {float(x.rsplit(' ',1)[1]) for x in strict_labels}=={1.0,1.6}
motion=[re.fullmatch(r'TEMPLE_TRIAGE_ACTUAL_LIVE_CAPSULE_WALL_RESULT actors=4 town_lots=18 frames=(\d+) capsule_checks=(\d+) overlap_count=0',x) for x in l if x.startswith('TEMPLE_TRIAGE_ACTUAL_LIVE_CAPSULE_WALL_RESULT ')]
assert len(motion)==1 and motion[0]
observed_frames,capsule_checks=map(int,motion[0].groups());assert observed_frames>0 and capsule_checks>=observed_frames
assert not any('TEMPLE_TRIAGE_ACTUAL_LIVE_CAPSULE_WALL_HOLD' in x for x in l)
rays=[x for x in l if x.startswith('TEMPLE_TRIAGE_INSIDE_ORIGIN_SIGHT_ACTUAL ')]
assert len(rays)==2 and all('strict_wall=true' in x and 'actual_senses_clear=false' in x for x in rays) and any('legacy_player=true' in x for x in rays)
for s in [
 'ordinary fresh title','ordinary cache crate','ordinary cache locker',
 'normal dawn with actual Ranger supply order','before actual Doc offer no alley/case',
 'ordinary Doc choice opens real triage and not distant fight',
 'all four actual authored capsule homes supported and static-overlap free','actual authored homes observed before combat',
 'actual proximity activates existing four-ghoul alley arena','exact source enemy roster',
 'ordinary accepted trigger shots clear actual alley; no forced damage',
 'actual authored quest case, not scenery','ordinary visible case reticle',
 'ordinary pickup records exactly once',
 'ordinary Doc delivery real rewards once' if case=='clinic' else 'ordinary Cass sale real alternate rewards once',
 'actual checkpoint saves fight/outcome exactly once','ordinary reload cannot repeat case, encounter or reward',
 'default-off opening Bell not activated by side triage']:
 exactly('INEZ PASS '+s)
assert l.count('INEZ PASS real live alley actor')==4
homes=[x for x in l if x.startswith('TEMPLE_TRIAGE_HOME_ACTUAL ')]
assert len(homes)==4 and all(' static_overlaps=[]' in x for x in homes)
assert sum(' kind=ghoul ' in x for x in homes)==3 and sum(' kind=ghoul_hardened ' in x for x in homes)==1
assert not any('TEMPLE_TRIAGE_HOME_SUPPORT_HOLD' in x for x in l)
diag=[x for x in l if x.startswith('TEMPLE_TRIAGE_COMBAT_DIAGNOSTIC ')]
assert sum(' reason=initial ' in x for x in diag)==1
assert sum(' reason=original_clear_gate ' in x for x in diag)==1
assert not any(' reason=original_alive_arena_gate_failed ' in x for x in diag)
waypoints=[x for x in l if x.startswith('TEMPLE_TRIAGE_WALK_WAYPOINT ')]
assert len(waypoints)==(29 if case=='clinic' else 21)

combat=[re.fullmatch(r'TEMPLE_TRIAGE_ACTUAL_COMBAT actors=4 accepted_shots=(\d+) ammunition_before=(\d+) ammunition_after=(\d+) hp_before=(\d+) hp_after=(\d+)',x) for x in l if x.startswith('TEMPLE_TRIAGE_ACTUAL_COMBAT ')]
assert len(combat)==1 and combat[0];shots,before,after,hpb,hpa=map(int,combat[0].groups())
assert shots>0 and before>after>=0 and hpb>0 and hpa>0
exactly(f'TEMPLE_TRIAGE_ORDINARY_NATIVE_RESULT outcome={case} actors=4 accepted_shots={shots} failures=0 scope=ordinary_walk_combat_case_choice_reload')
saves=list((out/'native-profile/data').rglob('first-watch.v1.json'));assert len(saves)==1
p=saves[0];assert p.is_file() and not p.is_symlink() and not p.with_name(p.name+'.tmp').exists()
raw=p.read_bytes();j=json.loads(raw)
assert j['zone_id']=='roundhouse' and j['day']==2 and j['player']['hp']>0 and j['runtime']['convoy']['route']=='deacon'
story=j['runtime']['story'];edge='triage_give' if case=='clinic' else 'triage_sell';other='triage_sell' if case=='clinic' else 'triage_give'
assert all(story['order'].count(x)==1 for x in ('triage_accept','triage_case',edge)) and other not in story['order']
assert 'alley_quiet' in story['marks'] and 'triage_open' in story['marks']
sha=lambda b:hashlib.sha256(b).hexdigest()
print(json.dumps({'status':'ACTUAL_PUBLIC_FALLBACK_ORDINARY_TRIAGE_PASS_PENDING_SOURCE_METADATA_POSTSEAL','outcome':case,'lots':18,'solid_boxes':18,'physical_alley_ray_contacts':2,'actual_observed_wall_physics_frames':observed_frames,'actual_live_capsule_checks':capsule_checks,'actual_wall_overlaps':0,'actual_inside_origin_rays':2,'actual_natural_exterior_sight_pass':True,'actors':4,'ordinary_authored_waypoint_contacts':len(waypoints),'accepted_shots':shots,'ammunition_before':before,'ammunition_after':after,'hp_before':hpb,'hp_after':hpa,'isolated_save_sha256':sha(raw),'save_bytes':len(raw),'day':j['day'],'route':j['runtime']['convoy']['route'],'outcome_edge':edge,'native_log_sha256':sha((out/'native.log').read_bytes()),'parser_log_sha256':sha((out/'parser.log').read_bytes()),'scope':'Actual canonical public fallback source geometry/ordinary gameplay, no private source art/device/frame-rate claim.'},indent=2))
