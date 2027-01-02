#!/usr/bin/env python3
"""Actual controlled native diagnosis only; not ordinary gameplay or production admission."""
import pathlib,json,hashlib,re,math,sys
assert not sys.flags.optimize
p=pathlib.Path(sys.argv[1])
assert (p/'parser.exit').read_text().strip()=='0' and (p/'native.exit').read_text().strip()=='0'
b=(p/'native.log').read_bytes();lines=b.decode().splitlines()
taa='WARNING: TAA is only available when using the Forward+ renderer.'
assert lines.count(taa)<=1
for i,x in enumerate(lines):
 if x==taa:
  assert i+1<len(lines) and lines[i+1].strip()=='at: viewport_set_use_taa (servers/rendering/renderer_viewport.cpp:1416)'
  continue
 assert not re.search(r'ERROR:|WARNING:|SCRIPT ERROR|Parse Error|INEZ FAIL|HOLD|Program crashed|ObjectDB|FATAL:|[Ff]ailed to (?:import|export|load|save)|[Aa]borted',x),x
assert not any(x.startswith('TEMPLE_TRIAGE_ORDINARY_NATIVE_RESULT ') for x in lines)
assert lines.count('INEZ PASS public all eighteen actual solid boxes and fallback meshes match source')==1
assert lines.count('INEZ PASS all four actual authored capsule homes supported and static-overlap free')==1
assert sum(x.startswith('PUBLIC_TEMPLE_FALLBACK_ACTUAL_RESULT lots=18 solid_boxes=18 exact_alley_width=2.7 live_ray_contacts=2') for x in lines)==1
scope_prefix='TEMPLE_CONTROLLED_NATIVE_SCOPE '
case_prefix='TEMPLE_CONTROLLED_NATIVE_CASE '
scope=[json.loads(x[len(scope_prefix):]) for x in lines if x.startswith(scope_prefix)]
assert len(scope)==1;s=scope[0]
assert s['mode']=='controlled_actor_placement_not_natural_gameplay'
assert s['source_lot'].endswith('/Temple/lot_11') and s['lot_rid'].startswith('RID(')
assert s['hardened_id']!=s['ordinary_id'] and s['hardened_rid']!=s['ordinary_rid']
assert s['hardened_kind']=='ghoul_hardened' and s['ordinary_kind']=='ghoul'
assert s['hardened_radius']==s['ordinary_radius']==.5 and s['hardened_height']==s['ordinary_height']==2
assert s['hardened_mask']==s['ordinary_mask']==s['hardened_layer']==s['ordinary_layer']==1
assert all(math.isclose(s[k],.001,rel_tol=1e-6) for k in ('hardened_margin','ordinary_margin'))
def vec(t):
 assert isinstance(t,str) and t.startswith('(') and t.endswith(')')
 a=tuple(map(float,t[1:-1].split(',')));assert len(a)==3 and all(math.isfinite(v) for v in a)
 return a
assert all(math.isclose(a,b,rel_tol=1e-6) for a,b in zip(vec(s['actual_box_size']),(12.3,9.1,12.3)))
assert math.isclose(s['actual_south_face'],99.65,rel_tol=1e-6)
assert vec(s['documented_step'])==(-.008113,0.,-.055746)
assert s['controlled_distances']==[.999,.995,.99,.98,.97]
cases=[json.loads(x[len(case_prefix):]) for x in lines if x.startswith(case_prefix)]
assert 1<=len(cases)<=5 and [r['distance'] for r in cases]==s['controlled_distances'][:len(cases)]
matched=[r for r in cases if r['status']=='actual_controlled_same_native_contact_match']
assert len(matched)==1 and cases[-1] is matched[0]
assert all(r['status'] in ('controlled_prior_not_exact_dynamic_only','controlled_no_exact_match') for r in cases[:-1])
r=matched[0];lot=s['source_lot'];lrid=s['lot_rid']
assert r['actual_prior']==s['documented_prior']==r['before_test']==r['after_test']
assert r['actor_unchanged'] is True and r['predicted_pose_matches_actual'] is True
assert r['original_mask']==1 and math.isclose(r['original_margin'],.001,rel_tol=1e-6)
def check_query(q,selfrid):
 assert q['self_rid']==selfrid and q['exclude_rids']==[selfrid] and q['mask']==1 and q['query_margin']==0.0
 assert q['count']==len(q['hits']) and 0<=q['count']<64
def only_dynamic(q,selfrid,other):
 check_query(q,selfrid);assert q['count']==1
 a=q['hits'][0];assert a['rid']==other and a['shape_index']==0 and a['character'] is True and a['static'] is False
only_dynamic(r['initial'],s['hardened_rid'],s['ordinary_rid'])
only_dynamic(r['blocker_initial'],s['ordinary_rid'],s['hardened_rid'])
assert r['initial']['body_pose']==s['documented_prior']
assert r['blocker_initial']['body_pose']==r['actual_blocker_pose']
ph=r['prediction'];ah=r['actual'];assert ph['hit'] is ah['hit'] is True
for key in ('path','rid','shape_index','normal','travel','remainder'):assert ph[key]==ah[key],key
assert ah['path']==lot and ah['rid']==lrid and ah['shape_index']==0
assert abs(vec(ah['normal'])[1])<=2e-6
for key in ('projected','actual_after'):
 q=r[key];check_query(q,s['hardened_rid'])
 assert any(x['path']==lot and x['rid']==lrid and x['shape_index']==ah['shape_index'] and x['static'] is True and x['character'] is False for x in q['hits']),q
assert r['projected']['body_pose']==r['actual_after']['body_pose'] and r['projected']['capsule_pose']==r['actual_after']['capsule_pose']
assert lines.count('TEMPLE_CONTROLLED_NATIVE_DIAGNOSIS_RESULT matched=1 scope=controlled_actual_scene_not_natural_gameplay_not_production_admission')==1
print(json.dumps({'status':'ACTUAL_CONTROLLED_NATIVE_TEST_ONLY_PREDICTION_MATCH_NO_PRODUCTION_ADMISSION','native_log_sha256':hashlib.sha256(b).hexdigest(),'scope':s,'matched_case':r,'attempt_count':len(cases)},indent=2,sort_keys=True))
