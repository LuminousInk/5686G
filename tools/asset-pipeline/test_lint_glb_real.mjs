/** Real CLI parser fixture, generated in memory and deleted after tests. */
import assert from 'node:assert/strict';
import { mkdtemp, writeFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { spawnSync } from 'node:child_process';

const cli=fileURLToPath(new URL('./lint_glb.mjs', import.meta.url));
const dir=await mkdtemp(join(tmpdir(),'ashfall-lint-'));
function fixture({roughness=.72, up=.0, external=false}={}) {
  const pos=Buffer.alloc(36);
  [-.5,up,0,.5,up,0,0,up+1,0].forEach((v,i)=>pos.writeFloatLE(v,i*4));
  const json={asset:{version:'2.0',generator:'Ashfall synthetic test fixture'},scene:0,
    scenes:[{nodes:[0]}],nodes:[{mesh:0,extras:{z_offset:0}}],meshes:[{primitives:[{attributes:{POSITION:0},material:0,mode:4}]}],
    materials:[{name:'synthetic',pbrMetallicRoughness:{roughnessFactor:roughness,metallicFactor:0}}],
    accessors:[{bufferView:0,componentType:5126,count:3,type:'VEC3',min:[-.5,up,0],max:[.5,up+1,0]}],
    bufferViews:[{buffer:0,byteOffset:0,byteLength:pos.length,target:34962}],
    buffers:[{byteLength:pos.length,...(external?{uri:'external.bin'}:{})}]};
  const text=Buffer.from(JSON.stringify(json)), jsonData=Buffer.alloc(Math.ceil(text.length/4)*4,0x20);text.copy(jsonData);
  const head=Buffer.alloc(20);head.write('glTF');head.writeUInt32LE(2,4);head.writeUInt32LE(20+jsonData.length+8+pos.length,8);
  head.writeUInt32LE(jsonData.length,12);head.writeUInt32LE(0x4e4f534a,16);
  const bin=Buffer.alloc(8);bin.writeUInt32LE(pos.length);bin.writeUInt32LE(0x004e4942,4);
  return Buffer.concat([head,jsonData,bin,pos]);
}
async function run(name,bytes) {
  const file=join(dir,name+'.glb');
  await writeFile(file,bytes,{flag:'wx'});
  const p=spawnSync(process.execPath,[cli,file],{encoding:'utf8',timeout:10000});
  assert.ifError(p.error);
  return p;
}
try {
  const positive=await run('valid',fixture());
  assert.equal(positive.status,0,positive.stderr||positive.stdout);
  const q=JSON.parse(positive.stdout);
  assert.equal(q.pass,true);assert.equal(q.triangles,1);assert.equal(q.drawCalls,1);assert.equal(q.vertices,3);assert.deepEqual(q.bounds.min,[-.5,0,0]);assert.deepEqual(q.bounds.max,[.5,1,0]);
  const bad=await run('roughness',fixture({roughness:.5}));assert.equal(bad.status,1,bad.stderr);assert.match(JSON.parse(bad.stdout).errors.join(' '),/uniform \.5 roughness/);
  const high=await run('float',fixture({up:.1}));assert.equal(high.status,1,high.stderr);assert.match(JSON.parse(high.stdout).errors.join(' '),/feet\/base plane/);
  const external=await run('external',fixture({external:true}));assert.equal(external.status,2);assert.match(external.stderr,/external\/data URI/);
  const invalid=await run('invalid',Buffer.from('not a GLB'));assert.equal(invalid.status,2);assert.match(invalid.stderr,/invalid GLB container/);
  console.log('Actual GLB CLI fixtures: 5/5 PASS (1 valid, 2 policy fail, 2 malformed/unsupported fail).');
} finally {await rm(dir,{recursive:true,force:true});}
