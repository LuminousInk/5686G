// Keep each Texas actor's original skin, outfit, vertex colours and motions.
// The fabric maps are shared by all actors, including on the Web build.
import {readFile,writeFile,mkdir} from 'node:fs/promises';
import {basename,join} from 'node:path';
import {getBounds,NodeIO,Format,Logger,Verbosity} from '@gltf-transform/core';
import {dedup,weld,simplify,prune} from '@gltf-transform/functions';
import {MeshoptSimplifier} from 'meshoptimizer';

const [source,destination]=process.argv.slice(2);
const plan=JSON.parse(await readFile(join(source,'plan.json'),'utf8'));
const io=new NodeIO().setLogger(new Logger(Verbosity.ERROR));
const out=join(destination,'models');
await mkdir(out,{recursive:true});
await MeshoptSimplifier.ready;
const inventory={};

function pack(json,bin) {
  delete json.buffers[0].uri;
  const block=Buffer.from(JSON.stringify(json));
  const pad=(n)=>Math.ceil(n/4)*4;
  const p=pad(block.length)+20;
  const total=p+8+pad(bin.length);
  const file=Buffer.alloc(total);
  const u=(i,v)=>file.writeUInt32LE(v,i);
  u(0,0x46546c67);u(4,2);u(8,total);u(12,p-20);u(16,0x4e4f534a);
  file.set(block,20);file.fill(32,20+block.length,p);
  u(p,total-p-8);u(p+4,0x004e4942);file.set(bin,p+8);
  return file;
}

function triangles(root) {
  const surfaces=root.listMeshes().flatMap(mesh=>mesh.listPrimitives());
  return surfaces.reduce((sum,s)=>sum+(s.getIndices()||s.getAttribute('POSITION')).getCount()/3,0);
}

// The supplies are authored as a single vertex-painted truck. Separate whole
// triangles on the six axle centres, preserving hub bolts, treads and paint.
function drivetrain(doc,scene) {
  const root=doc.getRoot(), body=scene.listChildren()[0], mesh=body.getMesh();
  const p=mesh.listPrimitives()[0], pos=p.getAttribute('POSITION').getArray();
  const index=p.getIndices().getArray();
  const axles=[2.4,-.896,-2.592].flatMap(z=>[-1.44,1.44].map(x=>[x,.768,z]));
  const groups=Array.from({length:7},()=>[]);
  function wheel(k){
    const x=pos[3*k],y=pos[3*k+1],z=pos[3*k+2];
    if(Math.abs(x)<1.09||y>1.57) return 0;
    return 1+axles.findIndex(([a,b,c])=>x*a>0 && (y-b)**2+(z-c)**2<.795**2);
  }
  for(let i=0;i<index.length;i+=3){
    const a=index[i],b=index[i+1],c=index[i+2],w=wheel(a);
    groups[w&&wheel(b)===w&&wheel(c)===w?w:0].push(a,b,c);
  }
  groups.forEach((triangles,i)=>{
    if(triangles.length<1200)throw Error("Wheel grouping failed");
    const center=i?axles[i-1]:[0,0,0], name=i?'Tire'+i:'Chassis';
    const vertices=[...new Set(triangles)], keys=new Map(vertices.map((n,i)=>[n,i]));
    const surface=doc.createPrimitive().setMaterial(p.getMaterial());
    const indices=doc.createAccessor().setType('SCALAR').setBuffer(root.listBuffers()[0])
      .setArray(new Uint32Array(triangles.map(n=>keys.get(n))));
    surface.setIndices(indices);
    for (const sem of p.listSemantics()) {
      const prev=p.getAttribute(sem), source=prev.getArray(), stride=prev.getElementSize();
      const copy=new source.constructor(stride*vertices.length);
      vertices.forEach((n,q)=>{
        for(let k=0;k<stride;k++)copy[q*stride+k]=source[n*stride+k]-(sem==='POSITION'?center[k]:0);
      });
      surface.setAttribute(sem,prev.clone().setArray(copy));
    }
    const object=doc.createMesh(name).addPrimitive(surface);
    if(!i)body.setMesh(object);
    else body.addChild(doc.createNode(name).setMesh(object).setTranslation(center));
  });
  mesh.dispose();
}

for (const [key,row] of Object.entries(plan)) {
  const doc=await io.read(join(source,row.path));
  const root=doc.getRoot();
  const scene=root.listScenes()[0];
  const {min,max}=getBounds(scene);
  const original=triangles(root);
  if (['water','ammo','cargo'].includes(key)) drivetrain(doc,scene);
  const skinned=root.listSkins().length>0;
  const actor=row.kind==='person';
  const target=actor?(original>145000?33400:18100):17400;
  if (actor && !skinned) throw Error('No skeleton on '+key);
  if (actor || row.kind==='prop') {
    for(const mesh of root.listMeshes()) for(const p of mesh.listPrimitives()) p.setAttribute('TANGENT',null);
    await doc.transform(dedup(),weld({overwrite:true}));
    if (original>target) await doc.transform(simplify({simplifier:MeshoptSimplifier,ratio:target/original,error:.011}));
    await doc.transform(prune({keepLeaves:true,keepAttributes:true}));
  }
  const {json,resources}=await io.writeJSON(doc,{format:Format.GLTF,basename:key});
  if (json.buffers.length!==1) throw Error('Expected a single geometry buffer for '+key);
  for (const image of json.images||[]) {
    const file=basename(image.uri);
    if (!/^[a-z0-9_-]+\.(png|jpe?g|webp)$/i.test(file)) throw Error('Image name '+file);
    image.uri='../fabric/'+file;
  }
  const body=pack(json,resources[json.buffers[0].uri]);
  const actions=root.listAnimations().map(a=>a.getName());
  inventory[key]={kind:row.kind,title:row.title,source:row.archive,
    min,max,triangles:triangles(root),actions,skinned};
  await writeFile(join(out,key+'.glb'),body);
  console.log(key,original,inventory[key].triangles,body.length,actions.length);
}
await writeFile(join(destination,'index.json'),JSON.stringify({version:1,models:inventory},null,2)+'\n');
