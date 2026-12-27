#!/usr/bin/env python3
"""Narrow fresh-unsigned Godot 4.6 Vulkan/provider AXML repair; no signing."""
import argparse, collections, copy, hashlib, json, pathlib, shutil, struct, subprocess, sys, zipfile
import apk_manifest_gate as gate
NO=0xffffffff
ANDROID=gate.ANDROID
U32=lambda b,o:struct.unpack_from("<I",b,o)[0]
def require(ok,msg):
    if not ok: raise ValueError(msg)
def sha(b): return hashlib.sha256(b).hexdigest()
def file_sha(p):
    with open(p,"rb") as f:return hashlib.file_digest(f,"sha256").hexdigest()
def unsigned(z,fp):
    names=z.namelist()
    require(len(names)==len(set(names)),"duplicate ZIP member")
    require(all(not n.startswith("/") and ".." not in pathlib.PurePosixPath(n).parts and "\\" not in n for n in names),"unsafe ZIP member")
    require(not any(i.flag_bits&1 or i.compress_type not in (zipfile.ZIP_STORED,zipfile.ZIP_DEFLATED) for i in z.infolist()),"encrypted/unsupported ZIP member")
    require(not any(n.upper().startswith("META-INF/") and (n.upper().endswith((".RSA",".DSA",".EC",".SF")) or n.upper().split("/")[-1].startswith("SIG-")) for n in names),"v1 signature markers")
    require(z.start_dir>=16,"invalid central directory offset")
    fp.seek(z.start_dir-16)
    require(fp.read(16)!=b"APK Sig Block 42","APK Signing Block present")
def zip_inventory(z):
    out={}
    for i in z.infolist():
        with z.open(i) as f:digest=hashlib.file_digest(f,"sha256").hexdigest()
        out[i.filename]=(i.compress_type,i.file_size,digest)
    return out
def patch_axml(b,package):
    before=gate.parse(b)
    require(gate.attr(before,"package",gate.STR,None)==package,"package mismatch")
    cs=list(gate.chunks(b))
    require([t for t,h,c in cs].count(1)==1 and [t for t,h,c in cs].count(0x180)==1,"expected one pool and map")
    require(cs[0][0]==1 and cs[1][0]==0x180,"expected leading pool/map")
    _,h,pool=cs[0]
    count,styles,flags,off,soff=struct.unpack_from("<5I",pool,8)
    require(h==28 and styles==0 and flags==0 and soff==0 and off==h+count*4,"unsupported pool shape (only unsorted UTF16 without styles)")
    ss=gate.stringpool(pool,h)
    _,mh,rmchunk=cs[1]
    require(mh==8,"resource map header")
    rm=[U32(rmchunk,o) for o in range(8,len(rmchunk),4)]
    require(len(rm)<=len(ss),"map bounds")
    newauth=package+".androidx-startup"
    require(newauth not in ss,"already contains target authority; not known malformed shape")
    require(len(newauth.encode("utf-16-le"))//2<0x8000,"new string too long")
    # Appending after original aligned string data keeps every old offset and byte;
    # old trailing zero padding becomes harmless interior padding.
    olddata=pool[off:]
    encoded=newauth.encode("utf-16-le")
    appended=struct.pack("<H",len(encoded)//2)+encoded+b"\0\0"
    body=olddata+appended
    body+=b"\0"*((-len(body))%4)
    offsets=pool[h:off]+struct.pack("<I",len(olddata))
    newpool=struct.pack("<HHI5I",1,28,28+len(offsets)+len(body),count+1,0,0,off+4,0)+offsets+body
    require(gate.stringpool(newpool,28)==ss+[newauth],"pool roundtrip")
    require(newpool[off+4:off+4+len(olddata)]==olddata,"old pool bytes changed")
    require(newpool[28:off]==pool[28:off],"old offsets changed")
    def string(i):
        if i==NO:return None
        require(i<len(ss),"bad original string ref");return ss[i]
    def rid(i):return rm[i] if i<len(rm) else 0
    def sid(x):
        arr=[i for i,y in enumerate(ss) if y==x]
        require(len(arr)==1,"expected unique string "+x);return arr[0]
    android=sid(ANDROID)
    # Record original references; resource map entry affects every use as attr name.
    ver_indices=set(); ver_refs=[]; changes=[]; out=[]; features={}; providers={}
    stack=[]
    for k,(t,h,c) in enumerate(cs):
        if k==0:out.append(newpool);continue
        if k==1:out.append(None);continue
        require(t in (0x100,0x101,0x102,0x103),"unexpected XML chunk")
        if t==0x103:
            ns,ni=struct.unpack_from("<II",c,h)
            require(stack and stack[-1]==(string(ns),string(ni)),"stack mismatch");stack.pop()
        if t!=0x102:out.append(c);continue
        ns,ni,ast,asz,ac,ii,ci,si=struct.unpack_from("<II6H",c,h)
        q=(string(ns),string(ni));path=tuple(x[1] for x in stack)+(q[1],)
        require(h==16 and ast==20 and asz==20 and h+ast+20*ac==len(c),"unknown start-element attribute layout")
        attrs={}
        for j in range(ac):
            o=h+ast+j*20;an,ai,raw,vsize,z,dt,val=struct.unpack_from("<IIIHBBI",c,o)
            key=(string(an),string(ai))
            require(key not in attrs and vsize==8 and z==0,"unknown or duplicate attribute")
            attrs[key]=(o,an,ai,raw,dt,val)
            if key[1]=="version":ver_refs.append((path,key,ai,k))
        node_name=attrs.get((ANDROID,"name"))
        role=string(node_name[5]) if node_name and node_name[4]==3 else None
        d=bytearray(c)
        def old_attr(name,expected):
            row=attrs.get((ANDROID,name));require(row is not None,"missing attr "+name)
            o,an,ai,raw,dt,val=row
            require(an==android and dt==3 and raw==val and string(val)==expected,"unexpected existing string attr "+name)
            return row
        def replace(name,row,raw,typ,value):
            o,an,ai,oldraw,olddt,oldval=row
            require(struct.unpack_from("<IIIHBBI",d,o)==(an,ai,oldraw,8,0,olddt,oldval),"overlapping update")
            struct.pack_into("<IIIHBBI",d,o,an,ai,raw,8,0,typ,value)
            changes.append((path,role,name,{"id":rid(ai),"type":olddt,"value":string(oldval)},{"id":0x01010519 if name=="version" else rid(ai),"type":typ,"value":newauth if typ==3 else value}))
        if path==("manifest","uses-feature") and role in ("android.hardware.vulkan.level","android.hardware.vulkan.version"):
            require(role not in features and q[0] is None and len(attrs)==3 and rid(node_name[2])==gate.IDS["name"],"unexpected Vulkan feature")
            islevel=role.endswith(".level")
            r=old_attr("required","false" if islevel else "true")
            v=old_attr("version","1" if islevel else "0x400003")
            require(rid(r[2])==gate.IDS["required"] and rid(v[2])==0 and v[2]>=len(rm),"unexpected Vulkan resource map")
            require([x[2] for x in attrs.values()]==[node_name[2],r[2],v[2]],"unexpected Vulkan attr order")
            ver_indices.add(v[2]);features[role]=k
            replace("required",r,NO,0x12,0 if islevel else NO)
            replace("version",v,NO,0x10 if islevel else 0x11,1 if islevel else 0x400003)
        if path==("manifest","application","provider"):
            require(role in ("androidx.core.content.FileProvider","androidx.startup.InitializationProvider") and role not in providers,"unexpected provider roster")
            r=old_attr("authorities",package+".fileprovider")
            require(rid(r[2])==gate.IDS["authorities"],"unexpected authority resource ID")
            providers[role]=k
            if role=="androidx.startup.InitializationProvider":replace("authorities",r,count,3,count)
        out.append(bytes(d));stack.append(q)
    require(not stack and set(features)=={"android.hardware.vulkan.level","android.hardware.vulkan.version"},"Vulkan roster")
    require(set(providers)=={"androidx.core.content.FileProvider","androidx.startup.InitializationProvider"},"provider roster")
    require(len(ver_indices)==1 and len(ver_refs)==2 and all(path==("manifest","uses-feature") and key==(ANDROID,"version") and k in features.values() and ai in ver_indices for path,key,ai,k in ver_refs),"version index must be exclusively referenced by these two attributes")
    vi=next(iter(ver_indices))
    require(vi>=len(rm) and vi<count and gate.IDS["version"] not in rm,"version map already present or invalid")
    newrm=rm+[0]*(vi-len(rm))+[gate.IDS["version"]]
    out[1]=struct.pack("<HHI",0x180,8,8+len(newrm)*4)+struct.pack("<"+"I"*len(newrm),*newrm)
    require(len(changes)==5,"expected exactly five attr updates")
    patched=struct.pack("<HHI",3,8,8+sum(map(len,out)))+b"".join(out)
    after=gate.parse(patched)
    expected=copy.deepcopy(before)
    for n in gate.children(expected,"uses-feature"):
        a=n["attrs"];nm=a.get((ANDROID,"name"),{}).get("value")
        if nm in features:
            level=nm.endswith(".level")
            a[(ANDROID,"required")]={"id":gate.IDS["required"],"type":0x12,"value":0 if level else NO,"raw":None}
            a[(ANDROID,"version")]={"id":gate.IDS["version"],"type":0x10 if level else 0x11,"value":1 if level else 0x400003,"raw":None}
    for n in gate.children(gate.one(expected,"application"),"provider"):
        if gate.attr(n,"name",gate.STR)=="androidx.startup.InitializationProvider":
            n["attrs"][(ANDROID,"authorities")]={"id":gate.IDS["authorities"],"type":3,"value":newauth,"raw":newauth}
    require(after==expected,"semantic tree mismatch beyond exact five approved mutations")
    # Independent raw chunk mask: only five 20-byte attr records may differ in nodes.
    altered=collections.Counter()
    for k,(t,h,old) in enumerate(cs):
        if k<2:continue
        new=out[k];require(len(old)==len(new),"node length changed")
        if old==new:continue
        require(k in features.values() or k==providers["androidx.startup.InitializationProvider"],"unexpected raw chunk delta")
        ast,asz,ac=struct.unpack_from("<3H",old,h+8)
        allowed=set()
        for j in range(ac):
            o=h+ast+j*asz;ai=U32(old,o+4)
            if (k in features.values() and ss[ai] in ("version","required")) or (k==providers["androidx.startup.InitializationProvider"] and ss[ai]=="authorities"):
                allowed.update(range(o+8,o+20));altered[k]+=1
        require(all(i in allowed for i,(x,y) in enumerate(zip(old,new)) if x!=y),"unapproved raw node byte delta")
    require(sorted(altered.values())==[1,2,2],"wrong raw attr delta count")
    return patched,{"changes":changes,"old_pool_count":count,"new_pool_count":count+1,"old_resource_map_count":len(rm),"new_resource_map_count":len(newrm),"version_name_string_index":vi,"semantic_and_raw_tree_parity":True}

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument("input",type=pathlib.Path);ap.add_argument("output",type=pathlib.Path)
    ap.add_argument("--input-sha256",required=True);ap.add_argument("--manifest-sha256",required=True)
    ap.add_argument("--package",required=True);ap.add_argument("--version-code",type=int,required=True);ap.add_argument("--version-name",required=True)
    ap.add_argument("--min-sdk",type=int,required=True);ap.add_argument("--target-sdk",type=int,required=True)
    ap.add_argument("--require-lib",action="append",default=[])
    a=ap.parse_args();created=False;verified=False
    try:
        require(a.input.is_file() and not a.input.is_symlink(),"input must be regular non-symlink")
        require(not a.output.exists() and not a.output.is_symlink() and a.input.resolve()!=a.output.resolve(),"output must be new distinct path")
        require(file_sha(a.input)==a.input_sha256,"input APK hash mismatch")
        with open(a.input,"rb") as fp,zipfile.ZipFile(fp) as zin:
            unsigned(zin,fp)
            require(zin.getinfo("AndroidManifest.xml").file_size<=2*1024*1024,"manifest too large")
            manifest=zin.read("AndroidManifest.xml")
            require(sha(manifest)==a.manifest_sha256,"input manifest hash mismatch")
            patched,detail=patch_axml(manifest,a.package)
            before=zip_inventory(zin)
            # Preserve all names, methods, archive/comment metadata, and member payloads.
            # Ordinary alignment is intentionally a separate later step.
            with open(a.output,"xb") as dest:
                created=True
                with zipfile.ZipFile(dest,"w",allowZip64=True) as zout:
                    zout.comment=zin.comment
                    for i in zin.infolist():
                        j=copy.copy(i)
                        if i.filename=="AndroidManifest.xml":
                            zout.writestr(j,patched)
                        else:
                            with zin.open(i) as inf,zout.open(j,"w") as outf:shutil.copyfileobj(inf,outf,1024*1024)
            require(file_sha(a.input)==a.input_sha256,"input changed during operation")
        with open(a.output,"rb") as fp,zipfile.ZipFile(fp) as zout:
            unsigned(zout,fp);after=zip_inventory(zout)
            require(list(before)==list(after),"ZIP names/order changed")
            expected=dict(before);expected["AndroidManifest.xml"]=(before["AndroidManifest.xml"][0],len(patched),sha(patched))
            require(after==expected,"non-manifest member method/size/payload changed")
            require(zout.testzip() is None,"output ZIP CRC failure")
            themed="res/mipmap-anydpi-v26/themed_icon.xml" in after
        # Reuse independently authored and previously tested binary validator.
        cmd=[sys.executable,str(pathlib.Path(gate.__file__).resolve()),str(a.output),"--package",a.package,"--version-code",str(a.version_code),"--version-name",a.version_name,"--min-sdk",str(a.min_sdk),"--target-sdk",str(a.target_sdk),"--vulkan","required","--vulkan-level","1","--vulkan-version","0x400003","--abi","arm64-only","--unsigned"]
        for lib in a.require_lib:cmd+=["--require-lib",lib]
        p=subprocess.run(cmd,capture_output=True,text=True,check=False)
        require(p.returncode==0,"independent manifest validator failed: "+p.stdout+p.stderr)
        gate_report=json.loads(p.stdout);require(gate_report.get("status")=="PASS","independent validator did not report PASS")
        verified=True
        print(json.dumps({"status":"MANIFEST_PASS_PENDING_AAPT_ALIGNMENT" if themed else "HOLD_THEMED_ICON_MISSING","input_sha256":a.input_sha256,"original_manifest_sha256":sha(manifest),"output_sha256":file_sha(a.output),"patched_manifest_sha256":sha(patched),"unchanged_members":len(before)-1,"member_sha_method_size_parity":True,"themed_icon_present":themed,"details":detail,"independent_manifest_validator":gate_report,"note":"Unsigned diagnostic only; both AAPT checks, resource consistency and ordinary zipalign validation still required. No signing/install."},indent=2))
        return 0 if themed else 2
    except Exception as e:
        # Delete only newly created output on failed correction; never delete input.
        if created and not verified:a.output.unlink()
        print(json.dumps({"status":"HOLD","error":str(e)}),file=sys.stderr);return 2
if __name__=="__main__":sys.exit(main())

