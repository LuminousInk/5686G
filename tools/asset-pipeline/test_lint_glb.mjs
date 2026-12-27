import assert from 'node:assert/strict';
import { inspectDocument, main } from './lint_glb.mjs';
const identity=[1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1];
function fixture({factor=.52,textureSize=[1024,1024],offset=0,positionY=0,duplicate=false,triangleMode=4}={}){
  const material={getMetallicRoughnessTexture:()=>null,getRoughnessFactor:()=>factor,getName:()=>'mat'};
  const position={getCount:()=>3,getElementSize:()=>3,getArray:()=>new Float32Array([-.5,positionY,0,.5,positionY,0,0,positionY+1,0]),getComponentType:()=>5126,getNormalized:()=>false};
  const primitive={getAttribute:()=>position,getIndices:()=>null,getMode:()=>triangleMode,getMaterial:()=>material};
  const mesh={listPrimitives:()=>[primitive]};
  const node=()=>({getMesh:()=>mesh,getWorldMatrix:()=>identity,listChildren:()=>[],getExtras:()=>({z_offset:offset})});
  const nodes=[node()];if(duplicate)nodes.push(node());
  const scene={listChildren:()=>nodes,getExtras:()=>({})};
  const root={getDefaultScene:()=>scene,getExtras:()=>({}),listTextures:()=>[{getSize:()=>textureSize,getName:()=>'tex'}]};
  return {getRoot:()=>root};
}
assert.equal(inspectDocument(fixture()).pass,true);
const duplicate=inspectDocument(fixture({duplicate:true}));
assert.equal(duplicate.triangles,2);assert.equal(duplicate.uniqueTriangles,1);
assert.equal(inspectDocument(fixture({duplicate:true}),{maxTriangles:1}).pass,false);
assert.match(inspectDocument(fixture({factor:.5})).errors.join(' '),/uniform .5/);
assert.match(inspectDocument(fixture({textureSize:[4096,1024]})).errors.join(' '),/texture resolution/);
assert.match(inspectDocument(fixture({offset:.03})).errors.join(' '),/z_offset/);
assert.match(inspectDocument(fixture({positionY:.05})).errors.join(' '),/feet/);
assert.match(inspectDocument(fixture({triangleMode:1})).errors.join(' '),/non-triangle/);
assert.equal(await main(['--help']),0);
assert.equal(await main(['not-glb.obj']),2);
console.log('GLB policy: 10 assertions PASS (mock documents; no real NodeIO dependency execution).');
