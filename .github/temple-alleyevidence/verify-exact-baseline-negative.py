import pathlib,sys,re,json,hashlib
out=pathlib.Path(sys.argv[1]); assert not sys.flags.optimize
assert (out/'parser.exit').read_text().strip()=='0'
assert (out/'native.exit').read_text().strip()=='1'
raw=(out/'native.log').read_bytes();l=raw.decode().splitlines();p=(out/'parser.log').read_text().splitlines()
taa='WARNING: TAA is only available when using the Forward+ renderer.'
for lane,lines in [('parser',p),('native',l)]:
 assert lines.count(taa)<=1
 for i,s in enumerate(lines):
  if s==taa:assert i+1<len(lines) and lines[i+1].strip()=='at: viewport_set_use_taa (servers/rendering/renderer_viewport.cpp:1416)'
  if lane=='native' and (s.startswith('TEMPLE_TRIAGE_ACTUAL_LIVE_CAPSULE_WALL_HOLD ') or s in ('INEZ FAIL actual living ghoul capsule intersects authored Town wall','INEZ FAIL actual scoped live ghoul Senses rejects the same inside-origin wall ray')):continue
  assert not re.search(r'ERROR:|WARNING:|Script Error|Parse Error|SCRIPT ERROR|FATAL:|FAIL |HOLD|[Ff]ailed to (?:import|export|load|save)|[Aa]borted',s) or s==taa,s
assert not any(x.startswith('TEMPLE_TRIAGE_ORDINARY_NATIVE_RESULT ') for x in l)
assert l.count('INEZ PASS public all eighteen actual solid boxes and fallback meshes match source')==1
homes=[x for x in l if x.startswith('TEMPLE_TRIAGE_HOME_ACTUAL ')];assert len(homes)==4 and all('static_overlaps=[]' in x for x in homes)
wall=[x for x in l if x.startswith('TEMPLE_TRIAGE_ACTUAL_LIVE_CAPSULE_WALL_HOLD ')]
failures=[x for x in l if x.startswith('INEZ FAIL ')]
assert len(failures)==1
cleanup='TEMPLE_TRIAGE_EXPECTED_NEGATIVE_STOCK_CLEANUP_COMPLETE exit=1'
assert l.count(cleanup)==1 and l.index(cleanup)>l.index(failures[0])
assert not any(x.startswith('TEMPLE_TRIAGE_EXPECTED_NEGATIVE_STOCK_CLEANUP_COMPLETE') and x!=cleanup for x in l)
if len(wall)==1:
 assert not any(x.startswith('TEMPLE_TRIAGE_INSIDE_ORIGIN_SIGHT_ACTUAL ') for x in l)
 assert 'collider=' in wall[0] and '/Temple/lot_' in wall[0] and 'actual_shape=' in wall[0] and 'actual_rid=' in wall[0] and 'brain_clock=' in wall[0]
 assert failures==['INEZ FAIL actual living ghoul capsule intersects authored Town wall']
 cause='actual_live_capsule_overlaps_town_wall'
else:
 assert not wall
 rays=[x for x in l if x.startswith('TEMPLE_TRIAGE_INSIDE_ORIGIN_SIGHT_ACTUAL ')]
 assert len(rays)==2 and all('strict_wall=true' in x for x in rays) and any('legacy_player=true' in x and 'actual_senses_clear=true' in x for x in rays)
 assert failures==['INEZ FAIL actual scoped live ghoul Senses rejects the same inside-origin wall ray']
 cause='actual_inside_origin_old_senses_reveals_player'
print(json.dumps({'status':'ACTUAL_EXPECTED_BASELINE_NEGATIVE_NO_RELEASE_CLAIM','reason':cause,'stock_cleanup_marker_count':1,'native_exit':1,'parser_exit':0,'native_log_sha256':hashlib.sha256(raw).hexdigest()},sort_keys=True))
