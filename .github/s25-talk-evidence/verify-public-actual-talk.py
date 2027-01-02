#!/usr/bin/env python3
"""Strict actual ordinary phone touch results/logs, no engine execution."""
import hashlib,json,pathlib,re,sys
assert not sys.flags.optimize
p,phase,branch=sys.argv[1:];p=pathlib.Path(p);assert phase in ['baseline','candidate'] and branch in ['gate','clinic']
assert (p/'parser.exit').read_text().strip()=='0' and (p/'native.exit').read_text().strip()==('1' if phase=='baseline' else '0')
H=lambda f:hashlib.sha256(f.read_bytes()).hexdigest();L={k:(p/(k+'.log')).read_text().splitlines() for k in ['parser','native']};native=L['native']
expected='INEZ FAIL actual ordinary talk touch committed on finger-down'
for kind,lines in L.items():
 assert sum(s.startswith('Godot Engine v4.6.3.stable.official.7d41c59c4 ') for s in lines)==1
 taa="WARNING: TAA is only available when using the Forward+ renderer."
 taa_stack="at: viewport_set_use_taa (servers/rendering/renderer_viewport.cpp:1416)"
 known=set();assert lines.count(taa)<=1
 if taa in lines:
  i=lines.index(taa);assert i+1<len(lines) and lines[i+1].strip()==taa_stack;known={i,i+1}
 for index,s in enumerate(lines):
  if index in known:continue
  if kind=='native' and phase=='baseline' and s==expected:continue
  assert not re.search(r'^\s*(?:WARNING:|ERROR:|SCRIPT ERROR:|FAIL\b|FATAL\b|PANIC\b|ABORTED\b|ObjectDB\b|Leaked instance\b|Resources still in use\b|at:|GDScript backtrace\b)|Parse Error:|INEZ FAIL|\bHOLD\b|Failed to load|ObjectDB instances leaked|[0-9]+ resources? still in use at exit|RID.*leak|Program crashed|AddressSanitizer|runtime error:|Segmentation fault|core dumped',s,re.I),s
once=lambda s: native.count(s)==1
for s in ['actual ordinary new campaign title','ordinary actual gate/clinic choice labels before touch','ordinary initial Inez choice before either mark','actual distinct visible choice hit rows within landscape phone viewport','ordinary drag-off point outside choice row']:
 assert once('INEZ PASS '+s),s
scope='scope=ordinary_real_phone_touch_ownership_save_not_device_benchmark'
terminal=f'S25_TALK_ORDINARY_NATIVE_RESULT branch={branch} mode={phase} failures=0 {scope}'
cleanup='S25_TALK_EXPECTED_BASELINE_STOCK_CLEANUP exit=1';save_sha=None
if phase=='baseline':
 for s in ['actual old touch commits exclusive story mark on finger-down before release','actual canceled old choice cannot undo committed mark']:
  assert once('INEZ PASS '+s),s
 assert once(expected) and once(cleanup) and native.index('INEZ PASS actual old touch commits exclusive story mark on finger-down before release')<native.index(expected)<native.index(cleanup)
 assert not any(s.startswith('S25_TALK_ORDINARY_NATIVE_RESULT') for s in native)
else:
 assert once(terminal) and expected not in native and cleanup not in native
 labels=['actual Back pad exists on genuine awaiting fading or unpainted ordinary line','pending dialogue Back press/cancel leaves talk open','matching touch Back dismisses actual awaiting fading or unpainted ordinary talk','actual unnumbered one-reply conversation line and painted advance area','one-reply touch down alone cannot advance','one-reply canceled release cannot advance','actual one-reply matching touch release advances exactly one line','actual one-reply probe closed without choosing either branch','conversation row finger-down alone does not activate','actual keyboard changes line while talk remains active','stale owning release cannot advance a different ordinary line','actual visible touch Back pad in ordinary talk','touch Back finger-down alone leaves real talk open','canceled Back release leaves real talk open','drag off Back then reenter cannot close talk','actual matching touch Back release closes real talk without choice','keyboard Back still closes ordinary talk','owning finger-down leaves ordinary choice untouched','second finger cannot activate competing story choice','canceled owner release leaves both story choices open','drag outside then reenter never rearms actual choice','release on different option cannot choose either','fresh matching press alone still does not activate','one matching release commits only actual intended branch, no crew or resource changes','ordinary save holds exact single selected mark','ordinary reload preserves chosen branch and convoy stock']
 for label in labels:assert once('INEZ PASS '+label),label
 signals=[s for s in native if s.startswith('S25_TALK_PENDING_LIVE ')];assert len(signals)==1
 r=re.match(r'S25_TALK_PENDING_LIVE variant=(empty_reply|hush|unpainted_live_revision) previous_revision=(\d+) live_revision=(\d+) painted_revision=(-?\d+) hush=([0-9.eE+-]+) reply_count=(\d+) mode=talk viewport=.+ back_point=',signals[0]);assert r,signals[0]
 variant,old_rev,live_rev,painted_rev,hush,replies=r.groups();old_rev,live_rev,painted_rev,replies=map(int,(old_rev,live_rev,painted_rev,replies));hush=float(hush);assert live_rev==old_rev+1
 assert (replies==0 if variant=='empty_reply' else hush>0.0 if variant=='hush' else painted_rev==old_rev and live_rev!=painted_rev),signals[0]
 save=p/'native-profile/data/LoneStarPlaytest/first-watch.v1.json';assert save.is_file() and not save.is_symlink();doc=json.loads(save.read_text());marks=doc['runtime']['story']['marks'];assert marks.count('inez_'+branch)==1 and 'inez_'+('clinic' if branch=='gate' else 'gate') not in marks;assert doc['schema_version']==1 and doc['zone_id']=='roundhouse';save_sha=H(save)
print(json.dumps({'status':'ACTUAL_EXPECTED_TOUCH_DOWN_BASELINE_NEGATIVE' if phase=='baseline' else 'ACTUAL_ORDINARY_TOUCH_OWNERSHIP_PASS_NOT_PHYSICAL_S25','branch':branch,'phase':phase,'native_log_sha256':H(p/'native.log'),'parser_log_sha256':H(p/'parser.log'),'save_sha256':save_sha,'pass_count':sum(s.startswith('INEZ PASS ') for s in native),'actual_pending_variant':variant if phase=='candidate' else None},sort_keys=True,indent=2))
