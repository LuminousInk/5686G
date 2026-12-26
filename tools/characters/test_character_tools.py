"""Standalone CPU-only synthetic tests. No Blender, downloads, real asset writes or Git."""
import json,struct,tempfile,unittest,subprocess,sys
from pathlib import Path
import numpy as np
from PIL import Image
import mpfb2_batch_npc as npc
import delight_tripo_albedo as tex
HERE=Path(__file__).resolve().parent
class TestCharacterTools(unittest.TestCase):
    def test_config(self):
        a={'schema_version':1,'npcs':[{'id':'crowd_01','kind':'human','macro':{'gender':.5,'race':{'asian':.2,'caucasian':.4,'african':.4}}}]}
        self.assertEqual(len(npc.validate_config(a)),1)
        for bad in ('mutant','bird'):
            x=json.loads(json.dumps(a));x['npcs'][0]['kind']=bad
            with self.assertRaises(ValueError):npc.validate_config(x)
        with tempfile.TemporaryDirectory()as d:
            p=Path(d)/'config.json';p.write_text(json.dumps(a))
            r=subprocess.run([sys.executable,str(HERE/'mpfb2_batch_npc.py'),'--validate-config',str(p)],capture_output=True,text=True,check=True)
            self.assertEqual(json.loads(r.stdout)['native_executed'],False)
    def test_delight(self):
        a=np.array([[[90,50,30,255],[90,50,30,0],[180,120,80,255]]],np.uint8)
        o,r=tex.delight(a,np.array([[.6,.6,1]],np.float32),np.ones((1,3),np.float32),1.3,.55,.6)
        self.assertTrue(np.all(o[0,0,:3]>a[0,0,:3]));self.assertTrue(np.array_equal(o[0,1:],tex.clamp_albedo_rgb(a)[0,1:]));self.assertTrue(np.array_equal(o[...,3],a[...,3]));self.assertLessEqual(r['gain_max'],1.300001)
        q,_=tex.delight(a,np.ones((1,3),np.float32),np.ones((1,3),np.float32));self.assertTrue(np.array_equal(q,tex.clamp_albedo_rgb(a)))
        with self.assertRaises(ValueError):tex.delight(a,np.ones((2,2)),np.ones((1,3)))
    def test_orm_cli_and_source_immutability(self):
        with tempfile.TemporaryDirectory() as root:
            d=Path(root);vals=[np.array([[0,127],[255,64]],np.uint8),np.full((2,2),178,np.uint8),np.full((2,2),33,np.uint8)]
            p=[d/f'{n}.png'for n in 'arm']
            for x,v in zip(p,vals):Image.fromarray(v).save(x)
            before=[tex.digest(x)for x in p];out=d/'packed.png'
            cmd=[sys.executable,str(HERE/'delight_tripo_albedo.py'),'orm','--ao',str(p[0]),'--roughness',str(p[1]),'--metallic',str(p[2]),'--output',str(out)]
            subprocess.run(cmd,capture_output=True,text=True,check=True)
            self.assertTrue(np.array_equal(np.asarray(Image.open(out)),np.stack(vals,2)));self.assertEqual(before,[tex.digest(x)for x in p])
            self.assertNotEqual(subprocess.run(cmd,capture_output=True).returncode,0)
            bad=d/'bad.png';Image.fromarray(np.array([[[1,2,3]]],np.uint8)).save(bad)
            with self.assertRaises(ValueError):tex.scalar(bad)
            with self.assertRaises(ValueError):tex.pack_orm(vals[0],vals[1],np.zeros((1,1),np.uint8))
    def test_delight_cli(self):
        with tempfile.TemporaryDirectory()as root:
            d=Path(root);a=d/'albedo.png';m=d/'mask.png';i=d/'illum.png';out=d/'out.png'
            Image.fromarray(np.full((4,4,3),80,np.uint8)).save(a);Image.fromarray(np.full((4,4),255,np.uint8)).save(m);Image.fromarray(np.full((4,4),120,np.uint8)).save(i)
            before=tex.digest(a);r=subprocess.run([sys.executable,str(HERE/'delight_tripo_albedo.py'),'delight','--albedo',str(a),'--mask',str(m),'--illumination',str(i),'--output',str(out)],capture_output=True,text=True,check=True)
            self.assertEqual(tex.digest(a),before);self.assertTrue(json.loads(r.stdout)['inputs_unchanged']);self.assertTrue(np.all(np.asarray(Image.open(out))>80))
    def test_glb_mock_valid_and_bad_weight(self):
        # Synthetic 52-joint graph and three triangle points. This validates parser/constraints only, not a native human mesh.
        names=list(dict.fromkeys(npc.BONE_MAP.values()));self.assertGreaterEqual(len(names),50)
        nodes=[{'name':'mock','children':[1]},{'name':'mesh','mesh':0,'skin':0}]
        ids={k:i+2 for i,k in enumerate(names)}
        nodes.extend({'name':x}for x in names)
        parent={'Spine':'Hips','Spine1':'Spine','Spine2':'Spine1','Neck':'Spine2','Head':'Neck'}
        for side in ('Left','Right'):
            parent.update({side+'Shoulder':'Spine2',side+'Arm':side+'Shoulder',side+'ForeArm':side+'Arm',side+'Hand':side+'ForeArm',side+'UpLeg':'Hips',side+'Leg':side+'UpLeg',side+'Foot':side+'Leg',side+'ToeBase':side+'Foot'})
        for name,id in ids.items():
            plain=name.split(':')[1];par=ids['mixamorig:'+parent[plain]]if plain in parent else (0 if plain=='Hips' else ids['mixamorig:Hips'])
            nodes[par].setdefault('children',[]).append(id)
            if plain.endswith('ToeBase'):nodes[id]['translation']=[0,0,.15]
        world={}
        def walk(k,m):
            world[k]=m@npc.matrix(nodes[k])
            for ch in nodes[k].get('children',[]):walk(ch,world[k])
        walk(0,np.eye(4));joints=list(ids.values())
        def fixture(path,bad=False,compressed=False,wrong_axis=False,bad_scale=False):
            data=bytearray();views=[];acc=[]
            def put(a,ctype,typ):
                while len(data)%4:data.append(0)
                start=len(data);raw=a.tobytes();data.extend(raw);views.append({'buffer':0,'byteOffset':start,'byteLength':len(raw)});acc.append({'bufferView':len(views)-1,'componentType':ctype,'count':len(a),'type':typ});return len(acc)-1
            pos=put(np.array([[-.1,0,0],[.1,0,0],[0,1.8,0]],'<f4'),5126,'VEC3')
            norm=put(np.array([[0,0,1]]*3,'<f4'),5126,'VEC3')
            ids0=put(np.zeros((3,4),'<u2'),5123,'VEC4');weights=put(np.tile([.5 if bad else 1,0,0,0],(3,1)).astype('<f4'),5126,'VEC4')
            ix=put(np.array([0,1,2],'<u2'),5123,'SCALAR')
            ib=put(np.stack([np.linalg.inv(world[x]).T.ravel()for x in joints]).astype('<f4'),5126,'MAT4')
            doc={'asset':{'version':'2.0'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':nodes,'meshes':[{'primitives':[{'attributes':{'POSITION':pos,'NORMAL':norm,'JOINTS_0':ids0,'WEIGHTS_0':weights},'indices':ix}]}],'skins':[{'joints':joints,'inverseBindMatrices':ib}],'buffers':[{'byteLength':len(data)}],'bufferViews':views,'accessors':acc}
            if compressed:doc['extensionsUsed']=['EXT_meshopt_compression']
            if wrong_axis:
                for node in doc['nodes']:
                    if node['name'].endswith('ToeBase'):node['translation']=[0,0,-.15]
            if bad_scale:doc['nodes'][1]['scale']=[1,1.1,1]
            j=json.dumps(doc,separators=(',',':')).encode();j+=b' '*(-len(j)%4);data+=b'\0'*(-len(data)%4);length=12+8+len(j)+8+len(data)
            path.write_bytes(struct.pack('<4sII',b'glTF',2,length)+struct.pack('<II',len(j),0x4e4f534a)+j+struct.pack('<II',len(data),0x004e4942)+data)
        with tempfile.TemporaryDirectory()as d:
            p=Path(d)/'mock.glb';fixture(p);r=npc.validate_glb(p,'mock');self.assertAlmostEqual(r['height_m'],1.8,places=5);self.assertEqual(r['weighted_vertices'],3)
            fixture(p,True)
            with self.assertRaises(ValueError):npc.validate_glb(p,'mock')
            for key in ('compressed','wrong_axis','bad_scale'):
                fixture(p,**{key:True})
                with self.assertRaises(ValueError):npc.validate_glb(p,'mock')
    def test_new_contracts_memory(self):
        a=np.array([[[0,255,20,7],[255,30,230,9]]],np.uint8)
        self.assertTrue(np.array_equal(tex.clamp_albedo_rgb(a),np.array([[[40,240,40,7],[240,40,230,9]]],np.uint8)))
        self.assertTrue(np.array_equal(tex.flip_normal_y(a,'directx'),np.array([[[0,0,20,7],[255,225,230,9]]],np.uint8)))
        self.assertTrue(np.array_equal(tex.flip_normal_y(a,'opengl'),a))
        for val in (127,128):
            r=np.full((2,2),val,np.uint8)
            with self.assertRaises(ValueError):tex.pack_orm(r,r,r)
        with self.assertRaises(ValueError):tex.checked_dimensions(Image.new('L',(2049,1)))
        tex.checked_dimensions(Image.new('L',(2048,1)))
        with self.assertRaises(ValueError):npc.require_uncompressed({'meshes':[{'primitives':[{'extensions':{'KHR_draco_mesh_compression':{}}}]}]})
        with self.assertRaises(ValueError):npc.require_unit_transform(np.diag([1,1.1,1,1]))
        npc.require_unit_transform(np.eye(4))
        with self.assertRaises(ValueError):npc.exporter_options(set())
        props={'export_format','use_selection','export_yup','export_apply','export_animations','export_skins','export_cameras','export_lights','export_def_bones','export_draco_mesh_compression_enable','export_force_sampling','export_all_influences','export_meshopt_compression_enable'}
        options=npc.exporter_options(props)
        self.assertTrue(options['export_def_bones'] and options['export_yup'])
        self.assertFalse(options['export_draco_mesh_compression_enable'] or options['export_meshopt_compression_enable'])
    def test_resize_cli(self):
        with tempfile.TemporaryDirectory() as root:
            d=Path(root);src=d/'big.png';out=d/'small.png'
            Image.new('RGB',(4096,1024),(90,120,160)).save(src);before=tex.digest(src)
            with Image.open(src) as im:
                with self.assertRaises(ValueError):tex.checked_dimensions(im)
            subprocess.run([sys.executable,str(HERE/'delight_tripo_albedo.py'),'resize','--input',str(src),'--kind','albedo','--output',str(out)],capture_output=True,text=True,check=True)
            with Image.open(out) as im:self.assertEqual(im.size,(2048,512));tex.checked_dimensions(im)
            self.assertEqual(before,tex.digest(src))
            im=Image.new('RGB',(3,4096),(128,128,255));norm=tex.resize_texture(im,'normal')
            self.assertEqual(norm.shape[:2],(2048,2));self.assertTrue(np.all(norm[...,2]>=254))
    def test_manifest_schema(self):
        from jsonschema import Draft202012Validator
        import copy
        obj=json.loads((HERE/'character_sources_manifest.json').read_text());schema=json.loads((HERE/'character_sources_manifest.schema.json').read_text())
        Draft202012Validator.check_schema(schema);v=Draft202012Validator(schema);v.validate(obj)
        for field,value in [('forward_axis','-Z'),('visual_root_y_rot_deg',0),('max_texture_px',4096),('uncompressed_glb',False)]:
            bad=copy.deepcopy(obj);bad['godot_import_contract'][field]=value;self.assertFalse(v.is_valid(bad))
        bad=copy.deepcopy(obj);bad['quality_budgets']['generation_face_limit_floor']=10000;self.assertFalse(v.is_valid(bad))
        bad=copy.deepcopy(obj);bad['pynifly']['local_windows_only']=False;self.assertFalse(v.is_valid(bad))
        bad=copy.deepcopy(obj);bad['pynifly']['linux_ci_invoke']=True;self.assertFalse(v.is_valid(bad))
        bad=copy.deepcopy(obj);bad['sketchfab_references'][3]['archive_authorized']=True;self.assertFalse(v.is_valid(bad))
    def test_manifest(self):
        a=json.loads((HERE/'character_sources_manifest.json').read_text());self.assertEqual(a['schema_version'],1);self.assertEqual(len(a['sources']),6);self.assertTrue(a['pipeline_gates']['foundation_validate'].startswith('PASS'));self.assertEqual(a['coordinates']['asset_forward'],'+Z');self.assertEqual(a['coordinates']['godot_visual_root_yaw_deg'],180);self.assertEqual(a['asset_contract']['normal_convention'],'opengl_y_plus');self.assertEqual(a['asset_contract']['max_texture_dimension'],2048);self.assertFalse(a['asset_contract']['draco'] or a['asset_contract']['meshopt']);self.assertTrue(a['pynifly']['local_windows_only']);self.assertFalse(a['pynifly']['linux_ci_invoke']);self.assertEqual(len(a['sketchfab_references']),5);self.assertFalse(any(x['underlying_ip_cleared'] or x['archive_authorized'] for x in a['sketchfab_references']));self.assertTrue(a['sketchfab_references'][3]['downloadable'])
if __name__=='__main__':unittest.main(verbosity=2)
