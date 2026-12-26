#!/usr/bin/env node
import { readFile, stat } from 'node:fs/promises';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { parseArgs } from 'node:util';

const caps={prop:25000,environment:75000,character:60000,hero:120000};
export function inspectDocument(doc, opts={}) {
  const {maxTriangles=caps.prop,maxTexture=2048,maxZOffset=.02,up='y',feetTolerance=.02,centerTolerance=.10}=opts;
  const errors=[], warnings=[], root=doc.getRoot(), scene=root.getDefaultScene();
  if(!scene) return {pass:false,errors:['no default scene'],warnings};
  const min=[Infinity,Infinity,Infinity],max=[-Infinity,-Infinity,-Infinity],seen=new Set();
  const meshes=new Set(); let triangles=0,uniqueTriangles=0,vertices=0,drawCalls=0;
  const materials=new Set();
  function triprim(p) {
    const pos=p.getAttribute('POSITION'), idx=p.getIndices();
    if(!pos || pos.getElementSize()!==3) {errors.push('invalid POSITION');return 0;}
    const count=idx?.getCount() ?? pos.getCount();
    if(idx) for(const index of idx.getArray()) if(index<0 || index>=pos.getCount()) {errors.push('index out of range');break;}
    // Game policy accepts triangles only (mode=4), not strips, lines or points.
    if(p.getMode()!==4 || count%3!==0) {errors.push('non-triangle primitive');return 0;}
    return count/3;
  }
  function visit(n) {
    if(seen.has(n)){errors.push('duplicate node traversal');return;} seen.add(n);
    const mesh=n.getMesh();
    if(mesh){
      if(n.getExtension?.('EXT_mesh_gpu_instancing')) errors.push('GPU instancing unsupported in this budget calculation');
      const matrix=n.getWorldMatrix(), first=!meshes.has(mesh); meshes.add(mesh);
      for(const p of mesh.listPrimitives()){
        const t=triprim(p); triangles+=t; if(first) uniqueTriangles+=t;
        const pos=p.getAttribute('POSITION');
        if(!pos) continue;
        vertices+=pos.getCount();drawCalls++;
        const a=pos.getArray();
        if(pos.getNormalized?.() || pos.getComponentType?.()!==5126) errors.push('quantized positions require explicit decode validation');
        for(let i=0;i<a.length;i+=3){
          const x=a[i],y=a[i+1],z=a[i+2];
          const v=[matrix[0]*x+matrix[4]*y+matrix[8]*z+matrix[12],matrix[1]*x+matrix[5]*y+matrix[9]*z+matrix[13],matrix[2]*x+matrix[6]*y+matrix[10]*z+matrix[14]];
          if(!v.every(Number.isFinite)){errors.push('nonfinite position');break;}
          for(let j=0;j<3;j++){min[j]=Math.min(min[j],v[j]);max[j]=Math.max(max[j],v[j]);}
        }
        const m=p.getMaterial(); if(m) materials.add(m);
        else warnings.push('primitive lacks named material');
      }
    }
    for(const ch of n.listChildren()) visit(ch);
  }
  for(const n of scene.listChildren()) visit(n);
  if(!drawCalls||!min.every(Number.isFinite)) errors.push('no finite drawable meshes');
  if(triangles>maxTriangles) errors.push('triangle budget exceeded');
  const textures=[];
  for(const t of root.listTextures()){
    const size=t.getSize();
    textures.push({name:t.getName(),size});
    if(!size||size.some(v=>!Number.isFinite(v)||v<=0||v>maxTexture)) errors.push('texture resolution unknown or exceeds limit: '+t.getName());
  }
  const roughness=[];
  for(const m of materials){
    const uniform=!m.getMetallicRoughnessTexture(), factor=m.getRoughnessFactor();
    roughness.push({name:m.getName(),factor,uniform});
    if(uniform&&Math.abs(factor-.5)<1e-6) errors.push('uniform .5 roughness: '+m.getName());
  }
  const axis=up==='z'?2:1, horizontal=[0,1,2].filter(i=>i!==axis);
  if(Math.abs(min[axis])>feetTolerance) errors.push('asset scene origin not at feet/base plane');
  if(horizontal.some(i=>Math.abs((min[i]+max[i])/2)>centerTolerance)) errors.push('asset scene origin not horizontally centered');
  const extraOffsets=[];
  for(const owner of [root,scene,...seen]){
    const value=owner.getExtras?.().z_offset;
    if(value!==undefined){
      extraOffsets.push(value);
      if(typeof value!=='number'||!Number.isFinite(value)||Math.abs(value)>maxZOffset) errors.push('z_offset exceeds limit or is invalid');
    }
  }
  if(!extraOffsets.length) warnings.push('no z_offset metadata; scene floor tested, downstream placement offset not verified');
  return {pass:errors.length===0,errors,warnings,triangles,uniqueTriangles,vertices,drawCalls,bounds:{min,max,up,restPose:true},textureCount:textures.length,textures,roughness,zOffsets:extraOffsets,limits:{maxTriangles,maxTexture,maxZOffset,feetTolerance,centerTolerance}};
}
export async function main(args=process.argv.slice(2)){
  try {
    const {values:v,positionals}=parseArgs({args,allowPositionals:true,options:{
      profile:{type:'string',default:'prop'},'max-triangles':{type:'string'},'max-texture':{type:'string',default:'2048'},
      'max-z-offset':{type:'string',default:'.02'},'feet-tolerance':{type:'string',default:'.02'},
      'center-tolerance':{type:'string',default:'.10'},up:{type:'string',default:'y'},help:{type:'boolean'}
    }});
    if(v.help){console.log('Usage: node lint_glb.mjs file.glb [--profile prop|environment|character|hero] [--max-triangles N] [--up y|z]');return 0;}
    if(positionals.length!==1||!positionals[0].toLowerCase().endsWith('.glb')||!Object.hasOwn(caps,v.profile)||!['y','z'].includes(v.up)) throw Error('invalid GLB path/profile/axis');
    const opts={maxTriangles:Number(v['max-triangles']??caps[v.profile]),maxTexture:Number(v['max-texture']),maxZOffset:Number(v['max-z-offset']),feetTolerance:Number(v['feet-tolerance']),centerTolerance:Number(v['center-tolerance']),up:v.up};
    if(!Number.isSafeInteger(opts.maxTriangles)||opts.maxTriangles<1||!Number.isSafeInteger(opts.maxTexture)||opts.maxTexture<1||opts.maxTexture>2048||Object.values(opts).some(x=>typeof x==='number'&&(!Number.isFinite(x)||x<0))||opts.maxZOffset>.02) throw Error('invalid budgets');
    const path=resolve(positionals[0]);
    if((await stat(path)).size>256*1024*1024) throw Error('GLB exceeds bounded inspection size');
    const bytes=await readFile(path);
    if(bytes.length<20||bytes.toString('ascii',0,4)!=='glTF'||bytes.readUInt32LE(4)!==2||bytes.readUInt32LE(8)!==bytes.length||bytes.readUInt32LE(16)!==0x4e4f534a)throw Error('invalid GLB container');
    const length=bytes.readUInt32LE(12); if(length>bytes.length-20)throw Error('invalid JSON chunk');
    const json=JSON.parse(bytes.subarray(20,20+length).toString('utf8'));
    // No external file loading, URL requests, or unresolved compression.
    if([...(json.buffers??[]),...(json.images??[])].some(x=>x.uri))throw Error('external/data URI not allowed; embed assets in GLB');
    if((json.extensionsUsed??[]).some(x=>['KHR_draco_mesh_compression','EXT_meshopt_compression','EXT_mesh_gpu_instancing'].includes(x)))throw Error('compressed/instanced asset requires dedicated decoder-aware validation');
    const {NodeIO}=await import('@gltf-transform/core');
    const {KHRONOS_EXTENSIONS}=await import('@gltf-transform/extensions');
    const doc=await new NodeIO().registerExtensions(KHRONOS_EXTENSIONS).readBinary(bytes);
    const report=inspectDocument(doc,opts);
    console.log(JSON.stringify({schema_version:1,path,...report},null,2));
    return report.pass?0:1;
  } catch(e){console.error('GLB lint HOLD:',e.message);return 2;}
}
if(process.argv[1] && import.meta.url===pathToFileURL(resolve(process.argv[1])).href) process.exitCode=await main();
