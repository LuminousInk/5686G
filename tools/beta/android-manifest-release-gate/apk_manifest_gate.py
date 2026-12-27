#!/usr/bin/env python3
import argparse,collections,json,pathlib,struct,sys,zipfile
NO=0xffffffff; ANDROID='http://schemas.android.com/apk/res/android'
IDS={'name':0x01010003,'exported':0x01010010,'authorities':0x01010018,'enabled':0x0101000e,'minSdkVersion':0x0101020c,'versionCode':0x0101021b,'versionName':0x0101021c,'targetSdkVersion':0x01010270,'glEsVersion':0x01010281,'required':0x0101028e,'targetActivity':0x01010202,'extractNativeLibs':0x010104ea,'version':0x01010519}
STR=3; INT={0x10,0x11}; BOOL=0x12
class Invalid(ValueError):pass
def must(ok,msg):
    if not ok:raise Invalid(msg)
def chunks(b):
    must(len(b)>=8,'AXML header');t,h,n=struct.unpack_from('<HHI',b)
    must(t==3 and h==8 and n==len(b),'not exact binary XML')
    p=h
    while p<n:
        must(p+8<=n,'chunk header')
        t,h,z=struct.unpack_from('<HHI',b,p)
        must(8<=h<=z and z%4==0 and p+z<=n,'chunk bounds/alignment')
        yield t,h,b[p:p+z];p+=z
    must(p==n,'AXML trailing data')
def stringpool(c,h):
    must(h>=28,'string pool header')
    count,styles,flags,off,soff=struct.unpack_from('<5I',c,8)
    must(count<=100000 and h+4*(count+styles)<=len(c),'string pool offsets')
    end=soff or len(c);must(h+4*(count+styles)<=off<=end<=len(c),'string pool data')
    data=c[off:end]
    def l8(p):
        v=data[p];return ((v&127)<<8|data[p+1],p+2) if v&128 else (v,p+1)
    def l16(p):
        v=struct.unpack_from('<H',data,p)[0]
        return (((v&32767)<<16)|struct.unpack_from('<H',data,p+2)[0],p+4) if v&32768 else (v,p+2)
    out=[]
    for i in range(count):
        p=struct.unpack_from('<I',c,h+i*4)[0];must(p<len(data),'string offset')
        if flags&0x100:
            chars,p=l8(p); size,p=l8(p)
            must(p+size<len(data) and data[p+size]==0,'UTF8 string boundary')
            s=data[p:p+size].decode('utf-8')
            must(len(s.encode('utf-16-le'))//2==chars,'UTF8 UTF16 length')
        else:
            chars,p=l16(p); size=2*chars
            must(p+size+2<=len(data) and data[p+size:p+size+2]==b'\0\0','UTF16 string boundary')
            s=data[p:p+size].decode('utf-16-le')
        out.append(s)
    return out
def parse(b):
    ss=None; rm=None; stack=[]; roots=[]; namespaces=[]
    def string(i):
        if i==NO:return None
        must(ss is not None and i<len(ss),'string index out of range')
        return ss[i]
    for t,h,c in chunks(b):
        if t==1:
            must(ss is None and not roots,'duplicate/late string pool');ss=stringpool(c,h)
        elif t==0x180:
            must(ss is not None and rm is None and h==8 and (len(c)-h)%4==0 and not roots,'resource map')
            rm=list(struct.unpack_from('<'+'I'*((len(c)-h)//4),c,h));must(len(rm)<=len(ss),'map bounds')
        elif t in (0x100,0x101):
            must(h==16 and len(c)==24,'namespace chunk');prefix,uri=struct.unpack_from('<II',c,h)
            pair=(string(prefix),string(uri))
            if t==0x100:namespaces.append(pair)
            else:
                must(namespaces and namespaces[-1]==pair,'namespace nesting');namespaces.pop()
        elif t==0x102:
            must(ss is not None and rm is not None and h==16 and len(c)>=h+20,'start element')
            ns,ni,ast,asz,ac,ii,ci,si=struct.unpack_from('<II6H',c,h);q=(string(ns),string(ni))
            must(q[1] is not None and ast>=20 and asz==20 and h+ast+ac*asz<=len(c),'attributes bounds')
            a={}
            for i in range(ac):
                p=h+ast+i*asz;nsi,ai,raw,vs,zero,dt,val=struct.unpack_from('<IIIHBBI',c,p)
                k=(string(nsi),string(ai))
                must(k[1] is not None and k not in a and vs==8 and zero==0,'duplicate or invalid typed attribute')
                a[k]={'id':rm[ai] if ai<len(rm) else 0,'type':dt,'value':string(val) if dt==STR else val,'raw':string(raw)}
            node={'q':q,'attrs':a,'children':[]}
            if stack:stack[-1]['children'].append(node)
            else:roots.append(node)
            stack.append(node)
        elif t==0x103:
            must(h==16 and len(c)==24 and bool(stack),'end element')
            ns,ni=struct.unpack_from('<II',c,h);must(stack[-1]['q']==(string(ns),string(ni)),'element nesting');stack.pop()
        elif t==0x104:must(h==16 and bool(stack),'CDATA outside node')
        else:raise Invalid('unsupported AXML chunk '+hex(t))
    must(ss is not None and rm is not None and len(roots)==1 and not stack and not namespaces,'incomplete AXML')
    must(roots[0]['q']==(None,'manifest'),'manifest root');return roots[0]
def children(n,k):return [x for x in n['children'] if x['q']==(None,k)]
def one(n,k):
    arr=children(n,k);must(len(arr)==1,'expected one '+k);return arr[0]
def attr(n,k,typ,ns=ANDROID,required=True):
    a=n['attrs'].get((ns,k))
    if a is None:must(not required,'missing '+n['q'][1]+' '+k);return None
    rid=IDS[k] if ns==ANDROID else 0;allowed=typ if isinstance(typ,set) else {typ}
    must(a['id']==rid and a['type'] in allowed,
         f'{n["q"][1]}.{k}: resource id {a["id"]:#010x}, type {a["type"]:#04x}; expected {rid:#010x}, {sorted(allowed)}')
    if a['type']==BOOL:must(a['value'] in (0,0xffffffff),'noncanonical bool '+k);return a['value']!=0
    if a['type']==STR:must(isinstance(a['value'],str),'missing string '+k)
    return a['value']
def main():
    p=argparse.ArgumentParser()
    p.add_argument('apk');p.add_argument('--package',required=True);p.add_argument('--version-code',type=int,required=True);p.add_argument('--version-name',required=True);p.add_argument('--min-sdk',type=int,required=True);p.add_argument('--target-sdk',type=int,required=True)
    p.add_argument('--vulkan',choices=('required','absent'),required=True)
    p.add_argument('--vulkan-version',type=lambda x:int(x,0),default=0x400003)
    p.add_argument('--vulkan-level',type=lambda x:int(x,0),default=1)
    p.add_argument('--level-required',action='store_true');p.add_argument('--abi',choices=('arm64-only','template-multi'),default='arm64-only')
    p.add_argument('--require-lib',action='append',default=[]);p.add_argument('--unsigned',action='store_true')
    p.add_argument('--launcher',default='com.godot.game.GodotAppLauncher');p.add_argument('--launcher-target',default='com.godot.game.GodotApp')
    a=p.parse_args();errors=[];report={}
    def check(label,fn):
        try:report[label]=fn()
        except (Invalid,ValueError,KeyError,IndexError,struct.error,UnicodeError,zipfile.BadZipFile,OSError) as e:errors.append(label+': '+str(e))
    def eq(got,want):
        must(got==want,f'expected {want!r}, got {got!r}');return got
    try:
      with zipfile.ZipFile(a.apk) as z,open(a.apk,'rb') as f:
        names=z.namelist();must(len(names)==len(set(names)),'duplicate zip names')
        must(all(not n.startswith('/') and '..' not in pathlib.PurePosixPath(n).parts and '\\' not in n for n in names),'unsafe ZIP entry path')
        must(not any(i.flag_bits&1 for i in z.infolist()),'encrypted ZIP member')
        f.seek(max(0,z.start_dir-16));block=f.read(16)==b'APK Sig Block 42'
        v1=[n for n in names if n.upper().startswith('META-INF/') and n.upper().endswith(('.RSA','.DSA','.EC','.SF'))]
        report['signing_markers']={'apk_signing_block_magic':block,'v1_markers':v1}
        if a.unsigned:check('unsigned_marker_check',lambda:eq((block,bool(v1)),(False,False)))
        check('zip_crc',lambda:eq(z.testzip(),None))
        info=z.getinfo('AndroidManifest.xml');must(info.file_size<=2*1024*1024,'manifest size bound');root=parse(z.read(info))
        check('package',lambda:eq(attr(root,'package',STR,None),a.package))
        check('version_code',lambda:eq(attr(root,'versionCode',INT),a.version_code))
        check('version_name',lambda:eq(attr(root,'versionName',STR),a.version_name))
        sdk=one(root,'uses-sdk')
        check('min_sdk',lambda:eq(attr(sdk,'minSdkVersion',INT),a.min_sdk))
        check('target_sdk',lambda:eq(attr(sdk,'targetSdkVersion',INT),a.target_sdk))
        app=one(root,'application')
        check('extract_native_libs',lambda:eq(attr(app,'extractNativeLibs',BOOL),True))
        def vulkan():
            found=collections.defaultdict(list)
            for n in children(root,'uses-feature'):
                name=attr(n,'name',STR,required=False)
                if name and name.startswith('android.hardware.vulkan.'):found[name].append(n)
            if a.vulkan=='absent':return eq(dict(found),{})
            want={'android.hardware.vulkan.level':(a.vulkan_level,a.level_required),'android.hardware.vulkan.version':(a.vulkan_version,True)}
            eq(set(found),set(want));values={}
            for name,(version,required) in want.items():
                eq(len(found[name]),1);n=found[name][0]
                values[name]={}
                for key,typ,w in [('version',INT,version),('required',BOOL,required)]:
                    check(name+'.'+key,lambda n=n,key=key,typ=typ,w=w:eq(attr(n,key,typ),w))
                    values[name][key]=n['attrs'].get((ANDROID,key))
            return values
        check('vulkan',vulkan)
        def providers():
            out={};allauth=set()
            for n in children(app,'provider'):
                name=attr(n,'name',STR);auth=attr(n,'authorities',STR)
                must(name not in out,'duplicate provider class '+name)
                parts=auth.split(';')
                must(all(x and chr(36)+'{' not in x and not any(c.isspace() for c in x) for x in parts),'invalid provider authority '+auth)
                must(len(parts)==len(set(parts)) and not allauth.intersection(parts),'duplicate provider authority '+auth)
                allauth.update(parts);out[name]=auth
                if name in ('androidx.core.content.FileProvider','androidx.startup.InitializationProvider'):eq(attr(n,'exported',BOOL),False)
            eq(out.get('androidx.core.content.FileProvider'),a.package+'.fileprovider')
            eq(out.get('androidx.startup.InitializationProvider'),a.package+'.androidx-startup')
            return out
        check('providers',providers)
        def launcher():
            acts=children(app,'activity');aliases=children(app,'activity-alias')
            byname={attr(n,'name',STR):n for n in acts};must(len(byname)==len(acts),'duplicate activity class')
            launched=[]
            for n in acts+aliases:
                name=attr(n,'name',STR)
                for it in children(n,'intent-filter'):
                    ac=[attr(x,'name',STR) for x in children(it,'action')]
                    ca=[attr(x,'name',STR) for x in children(it,'category')]
                    if 'android.intent.action.MAIN' in ac and 'android.intent.category.LAUNCHER' in ca:
                        launched.append(name);eq(attr(n,'exported',BOOL),True)
                        en=attr(n,'enabled',BOOL,required=False);must(en is None or en,'launcher disabled')
                        if n['q'][1]=='activity-alias':
                            target=eq(attr(n,'targetActivity',STR),a.launcher_target);must(target in byname,'launcher target activity missing')
                            en=attr(byname[target],'enabled',BOOL,required=False);must(en is None or en,'target disabled')
                        else:eq(name,a.launcher_target)
            return eq(launched,[a.launcher])
        check('launcher',launcher)
        def libs():
            native=[n.split('/') for n in names if n.startswith('lib/') and n.endswith('.so')]
            must(all(len(x)==3 for x in native),'unexpected native path')
            want={'arm64-v8a'} if a.abi=='arm64-only' else {'arm64-v8a','armeabi-v7a','x86','x86_64'}
            abi={x[1] for x in native};eq(abi,want)
            present={x[2] for x in native if x[1]=='arm64-v8a'}
            for lib in ['libgodot_android.so','libc++_shared.so']+a.require_lib:must(lib in present,'missing arm64 '+lib)
            for lib in present:
                with z.open('lib/arm64-v8a/'+lib) as lf:head=lf.read(20)
                must(len(head)==20 and head[:6]==b'\x7fELF\x02\x01' and struct.unpack_from('<HH',head,16)==(3,183),'not ELF64 little-endian AArch64 shared library '+lib)
            return {'abis':sorted(abi),'arm64_libraries':sorted(present)}
        check('native_libraries',libs)
    except (Invalid,ValueError,KeyError,IndexError,struct.error,UnicodeError,zipfile.BadZipFile,OSError) as e:errors.append('APK/AXML: '+str(e))
    print(json.dumps({'status':'PASS' if not errors else 'HOLD','report':report,'errors':errors,'scope':'read-only binary manifest and ZIP/ELF structural checks, not signing verification, install, rendering or phone test'},indent=2))
    return 0 if not errors else 2
if __name__=='__main__':sys.exit(main())
