"""Standalone draft narrative/DM4-subset validator; does not import Godot or the unavailable foundation."""
import argparse, copy, hashlib, json, re
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
ID=r"[a-z][a-z0-9_]*"
CALL=re.compile(r'Act1Narrative\.(\w+)\((.*)\)')
def call(expr):
    m=CALL.fullmatch(expr);assert m,expr
    return m[1],json.loads("["+m[2]+"]")
def check_call(expr,methods,trans,quest_map,flags,npcs):
    method,args=call(expr);assert method in methods and all(isinstance(x,str) for x in args),(method,args)
    if method in ("apply","can_apply"):assert len(args)==1 and args[0] in trans,(method,args)
    elif method=="has_flag":assert len(args)==1 and args[0] in flags,(method,args)
    elif method=="is_stage":assert len(args)==2 and args[0] in quest_map and args[1] in quest_map[args[0]],(method,args)
    elif method=="request_trade":assert args==["ticket"] and args[0] in npcs
    else:raise AssertionError(method)
    return method,args

def parse_dialogue(text):
    """Validate the exact conservative syntax subset this delivery uses, not a full DM4 parser."""
    cues={};cue=None;conditional=False;need_body=False;previous_condition=False
    references=[];mutations=[];conditions=[]
    for num,line in enumerate(text.splitlines(),1):
        if not line:continue
        assert not line.endswith(" "),num
        if line.startswith("~ "):
            assert not need_body,num
            cue=line[2:]
            assert re.fullmatch(ID,cue) and cue not in cues,num
            cues[cue]=[];conditional=False;previous_condition=False
            continue
        assert cue is not None,num
        cues[cue].append(line)
        if line.startswith("\t"):
            assert conditional and need_body and re.fullmatch(r"[^:\t]+: .+",line[1:]),num
            need_body=False
            continue
        assert not need_body,num
        if line.startswith(("if ","elif ")) or line=="else":
            if line.startswith("elif ") or line=="else":assert previous_condition,num
            if line!="else":conditions.append((cue,line.split(" ",1)[1]))
            conditional=True;previous_condition=line!="else";need_body=True
            continue
        conditional=False;previous_condition=False
        if line.startswith("- "):
            m=re.fullmatch(r"- (.+?)(?: \[if (.+) /\])? => ("+ID+r"|END)",line);assert m,num
            assert "[" not in m[1] and "]" not in m[1],num
            if m[2]:conditions.append((cue,m[2]))
            references.append((cue,m[3]))
        elif line.startswith("=> "):
            to=line[3:];assert re.fullmatch(ID+r"|END",to),num
            references.append((cue,to))
        elif line.startswith("$> "):
            mutations.append((cue,line[3:]))
        else:assert re.fullmatch(r"[^:\t]+: .+",line),num
    assert not need_body and "start" in cues and all(cues.values())
    assert all(t=="END" or t in cues for _,t in references)
    reached={"start"};old=set()
    while old!=reached:
        old=set(reached);reached.update(b for a,b in references if a in reached and b!="END")
    assert reached==set(cues),(reached,set(cues))
    assert all(any(a==cue for a,b in references)for cue in cues),"implicit cue fallthrough"
    return cues,mutations,conditions,references

def validate(dialogues,manifest,qdoc,papers,mirrors):
    assert manifest["schema_version"]==qdoc["schema_version"]==papers["schema_version"]=="0.1.0-draft"
    assert manifest["field_papers_file"]=="field_papers.json"
    assert manifest["dialogue_manager"]=="4.x" and manifest["godot_minimum"]=="4.6"
    assert qdoc["playable_origin"]=="roundhouse" and qdoc["status"]=="pending_exact_foundation_adapter"
    factions=set(qdoc["faction_ids_draft"]);assert factions=={"roundhouse","lone_star","palo_pinto_ranch"}
    qs=qdoc["quests"];assert len(qs)==3 and len({q["id"]for q in qs})==3
    qmap={q["id"]:{s["id"] for s in q["stages"]} for q in qs};trans={};owner={};flags=set()
    for q in qs:
        stages=qmap[q["id"]];assert len(stages)==len(q["stages"]) and q["initial_stage"] in stages
        terms=set(q["terminal_stages"]);assert len(terms)==3 and terms<=stages
        for t in q["transitions"]:
            k=t["id"];assert re.fullmatch(ID,k) and k not in trans
            assert t["from"] in stages and t["to"] in stages and t["from"] not in terms and t["from"]!=t["to"]
            assert t["terminal"]==(t["to"] in terms)
            assert type(t["reward"]["caps"]) is int and t["reward"]["caps"]>=0
            assert all(f in factions and type(delta)is int for f,delta in t["reward"]["reputation"].items())
            assert t["trigger"]["kind"] in {"world_event","dialogue"}
            if t["trigger"]["kind"]=="dialogue":assert t["trigger"]["actor_id"]==q["giver_id"] and re.fullmatch(ID,t["trigger"]["cue"])
            else:assert t["trigger"]["actor_id"]=="world" and t["trigger"]["cue"]is None
            assert all(re.fullmatch(ID,f) for f in t["set_flags"]) and len(t["set_flags"])==len(set(t["set_flags"]))
            if t["terminal"]:assert t["choice_id"] and t["reward"]["caps"]>0
            else:assert t["choice_id"]is None and t["reward"]=={"caps":0,"reputation":{}}
            trans[k]=t;owner[k]=q["id"];flags.update(t["set_flags"])
        reached={q["initial_stage"]};old=set()
        while old!=reached:
            old=set(reached);reached.update(t["to"]for t in q["transitions"]if t["from"]in reached)
        assert reached==stages
    assert len(trans)==16 and all(set(t["requires"])<=flags for t in trans.values())
    assert all(set(q["prerequisites"])<=flags for q in qs)
    npcs={d["npc_id"] for d in manifest["dialogues"]};assert npcs==set(dialogues)==set(mirrors)=={q["giver_id"]for q in qs}
    actual_events={};counts={}
    for d in manifest["dialogues"]:
        npc=d["npc_id"];text=dialogues[npc];cues,mutations,conditions,_=parse_dialogue(text)
        assert d["entry_cue"]=="start" and d["cues"]==list(cues)
        mirror=mirrors[npc]
        assert mirror["npc_id"]==npc and mirror["entry_cue"]=="start" and mirror["quest_id"]==d["quest_id"]
        assert mirror["source_sha256"]==hashlib.sha256(text.encode()).hexdigest()
        assert mirror["cues"]==[{"id":cue,"lines":lines}for cue,lines in cues.items()]
        assert mirror["event_cues"]==d["event_cues"]
        for cue,expr in conditions:check_call(expr,{"can_apply","is_stage","has_flag"},trans,qmap,flags,npcs)
        for cue,expr in mutations:
            method,args=check_call(expr,{"apply","request_trade"},trans,qmap,flags,npcs)
            if method=="apply":
                k=args[0];assert k not in actual_events and trans[k]["trigger"]=={"kind":"dialogue","actor_id":npc,"cue":cue}
                actual_events[k]=(npc,cue)
        assert {(e["transition_id"],e["cue"])for e in d["event_cues"]}=={(k,cue)for k,(n,cue)in actual_events.items()if n==npc}
        counts[npc]={"cues":len(cues),"mutations":len(mutations),"gates":len(conditions)}
    assert set(actual_events)=={k for k,t in trans.items()if t["trigger"]["kind"]=="dialogue"}
    assert len(papers["papers"])==4 and {p["id"]for p in papers["papers"]}=={"webb_airfield_plaque","roundhouse_maintenance_log","shed9_warning","brazos_waybill_note"}
    assert all(p["fictional"] is True and len(p["text"].split())<=65 for p in papers["papers"])
    # Reference quest model, not a claim about the Godot foundation implementation.
    state0={"stage":{q["id"]:q["initial_stage"]for q in qs},"flags":set(),"caps":0,"rep":{f:0 for f in factions},"applied":set()}
    def allowed(s,k):
        t=trans[k];return s["stage"][owner[k]]==t["from"] and set(t["requires"])<=s["flags"] and k not in s["applied"]
    def apply(s,k):
        if not allowed(s,k):return False
        t=trans[k];s["stage"][owner[k]]=t["to"];s["flags"].update(t["set_flags"]);s["caps"]+=t["reward"]["caps"]
        for f,v in t["reward"]["reputation"].items():s["rep"][f]+=v
        s["applied"].add(k);return True
    auto=set(qdoc["automatic_world_events"]);assert auto=={"dealer_unlock","scout_unlock"}
    reached_events=set();completions=[];replay_attempts=0
    def visit(s,path):
        nonlocal replay_attempts
        while True:
            ready=[k for k in sorted(auto)if allowed(s,k)]
            if not ready:break
            assert len(ready)==1;k=ready[0];assert apply(s,k);reached_events.add(k);path=path+(k,)
        # No rewarded transition can be replayed. Includes every transition actually applied.
        for k in s["applied"]:
            before=copy.deepcopy(s);assert not apply(s,k) and s==before;replay_attempts+=1
        nxt=[k for k in sorted(trans)if allowed(s,k)]
        if not nxt:
            assert "act1_complete"in s["flags"] and all(s["stage"][q["id"]]in q["terminal_stages"]for q in qs)
            assert sum(trans[k]["terminal"]for k in s["applied"])==3
            assert s["caps"]==sum(trans[k]["reward"]["caps"]for k in s["applied"])
            completions.append((path,s));return
        assert "act1_complete"not in s["flags"]
        for k in nxt:
            n=copy.deepcopy(s);assert apply(n,k);reached_events.add(k);visit(n,path+(k,))
    assert not allowed(state0,"dealer_accept") and not allowed(state0,"scout_accept") and not allowed(state0,"pilot_clinic")
    visit(copy.deepcopy(state0),())
    assert reached_events==set(trans) and len(completions)==27
    assert len({tuple(sorted(s["stage"].items()))for _,s in completions})==27
    assert min(s["caps"]for _,s in completions)==60 and max(s["caps"]for _,s in completions)==115
    return {"status":"PASS_STANDALONE_DRAFT_VALIDATION","quests":len(qs),"source_dialogues":counts,"transitions":len(trans),"field_papers":len(papers["papers"]),"complete_choice_paths":len(completions),"idempotency_replay_attempts":replay_attempts,"caps_range":[60,115],"runtime_integration":"BLOCKED: DM4 addon, Act1Narrative adapter and dialogue import path are not wired in the verified foundation"}

def main():
    d=ROOT/"content"/"dialogue";q=ROOT/"content"/"quests"
    read=lambda p:json.loads(p.read_text(encoding="utf-8"))
    m=read(d/"act1_dialogue_manifest.json")
    dialogue={x["npc_id"]:(d/x["file"]).read_text(encoding="utf-8")for x in m["dialogues"]}
    mirror={x["npc_id"]:read(d/(x["npc_id"]+".json"))for x in m["dialogues"]}
    print(json.dumps(validate(dialogue,m,read(q/"act1_quests.json"),read(d/m["field_papers_file"]),mirror),indent=2))
if __name__=="__main__":main()
