#!/usr/bin/env python3
"""Diagnosis only: match actual same strict moving-prior wall failure and native test-only prediction."""
import pathlib,sys,json,re,hashlib,math
assert not sys.flags.optimize
p=pathlib.Path(sys.argv[1]);receipt=json.loads((p/'actual-expected-negative-receipt.json').read_text())
assert receipt['reason']=='actual_live_capsule_overlaps_town_wall' and receipt['native_exit']==1 and receipt['parser_exit']==0 and receipt['stock_cleanup_marker_count']==1
b=(p/'native.log').read_bytes();assert hashlib.sha256(b).hexdigest()==receipt['native_log_sha256'];lines=b.decode().splitlines()
holds=[x for x in lines if x.startswith('TEMPLE_TRIAGE_ACTUAL_LIVE_CAPSULE_WALL_HOLD ')]
assert len(holds)==1
w=holds[0];m=re.search(r'id=(\d+) role=(\S+) physics_frame=(\d+) sample=\d+ collider=(\S+) .*? actual_rid=(RID\(\d+\)) actual_shape_index=(\d+) .*? brain_clock=(\d+)',w);assert m,w
actor=int(m[1]);role=m[2];frame=int(m[3]);lot=m[4];rid=m[5];idx=int(m[6]);brain=int(m[7])
prefix='TEMPLE_TRIAGE_SAFE_MOTION_TRANSACTION_TRIGGER_ACTUAL '
matches=[]
def vec(s):
 assert s.startswith('(') and s.endswith(')')
 v=tuple(map(float,s[1:-1].split(',')));assert len(v)==3 and all(math.isfinite(x) for x in v)
 return v
for l in lines:
 if not l.startswith(prefix):continue
 t=json.loads(l[len(prefix):])
 if t['actor']!=actor or t['physics_frame'] not in (frame,frame-1) or t['brain_clock']!=brain:continue
 assert t['role']==role
 prior=t['pre_primary'];assert prior['clear'] is False and 0<prior['query_hits']<64 and any(x['dynamic_character'] is True for x in prior['hits'])
 assert len(prior['hits'])==prior['query_hits'] and prior['exclude_rids']==[prior['self_rid']]
 assert prior['query_margin']==0.0 and math.isclose(prior['body_safe_margin'],0.001,rel_tol=1e-6)
 pred=t['unsafe_prior_prediction'];actual=t['primary'];ph=pred['predicted_hit']
 assert pred['actor_unchanged'] is True and pred['before_test_pose']==pred['after_test_pose']==prior['requested_body_transform']
 assert ph['hit'] is True and actual['hit'] is True
 for k in ('path','rid','shape_index'):assert ph[k]==actual[k]
 assert (actual['path'],actual['rid'],actual['shape_index'])==(lot,rid,idx)
 assert vec(ph['normal'])==vec(actual['normal']) and abs(vec(ph['normal'])[1])<=2e-6
 assert vec(ph['travel'])==vec(actual['travel']) and vec(ph['remainder'])==vec(actual['remainder'])
 proj=pred['projected_town'];post=t['after_primary']
 assert pred['predicted_pose_matches_actual'] is True
 assert pred['actual_primary_pose']==post['body_transform']==proj['projected_body_transform']
 assert proj['actual_actor_transform']==prior['requested_body_transform']
 assert proj['projected_capsule_transform']==post['capsule_transform']
 assert proj['mask']==post['mask']==prior['mask'] and proj['query_margin']==post['query_margin']==0.0
 assert 'status' not in proj and 'status' not in post and 0<=proj['query_hits']<64 and 0<=post['query_hits']<64
 for snap in (proj,post,t['after_primary_restore'],t['after_lower']):
  assert [(x['path'],x['rid'],x['shape_index']) for x in snap['town_contacts']]==[(lot,rid,idx)]
 assert len(t['restores'])==1 and t['restores'][0]['restored'] is False and t['restores'][0]['reason']=='prior_not_proven'
 matches.append(t)
assert len(matches)==1,('No exact same dynamic-occupied prior failure matched native prediction',actor,frame,len(matches))
print(json.dumps({'status':'ACTUAL_UNSAFE_PRIOR_NATIVE_TEST_ONLY_PREDICTION_MATCHED_STRICT_FAILURE_DIAGNOSIS_ONLY','native_log_sha256':receipt['native_log_sha256'],'failed_actor':actor,'failed_physics_frame':frame,'actual_same_wall':lot,'actual_rid':rid,'actual_shape_index':idx,'trace':matches[0]},indent=2,sort_keys=True))
