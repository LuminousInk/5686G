import {NodeIO} from '@gltf-transform/core';
import {ALL_EXTENSIONS} from '@gltf-transform/extensions';
import {dequantize} from '@gltf-transform/functions';
import {MeshoptDecoder} from 'meshoptimizer';
import fs from 'node:fs';
import crypto from 'node:crypto';
await MeshoptDecoder.ready;
const io=new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({'meshopt.decoder':MeshoptDecoder});
const input=process.argv[2];
const d=await io.read(input);
function summary(doc){
 const r=doc.getRoot();
 return {meshes:r.listMeshes().map(m=>({name:m.getName(),primitives:m.listPrimitives().map(p=>({mode:p.getMode(),vertices:p.getAttribute('POSITION')?.getCount(),indices:p.getIndices()?.getCount(),material:p.getMaterial()?.getName()}))})),nodes:r.listNodes().map(n=>({name:n.getName(),translation:n.getTranslation(),rotation:n.getRotation(),scale:n.getScale(),children:n.listChildren().map(c=>c.getName()),mesh:n.getMesh()?.getName()})),materials:r.listMaterials().map(m=>({name:m.getName(),color:m.getBaseColorTexture()?.getName(),normal:m.getNormalTexture()?.getName(),orm:m.getMetallicRoughnessTexture()?.getName(),ao:m.getOcclusionTexture()?.getName()})),textures:r.listTextures().map(t=>({name:t.getName(),mime:t.getMimeType(),sha:crypto.createHash('sha256').update(t.getImage()).digest('hex')}))};
}
const before=summary(d);console.log('source decoded',before.meshes.length,before.nodes.length,before.materials.length,before.textures.length);
const ext=d.getRoot().listExtensionsUsed().find(x=>x.extensionName==='EXT_meshopt_compression');if(ext)ext.dispose();
await d.transform(dequantize());
const after=summary(d);
let countsEqual=JSON.stringify(before.meshes)===JSON.stringify(after.meshes);
let texEqual=JSON.stringify(before.textures)===JSON.stringify(after.textures);
let matEqual=JSON.stringify(before.materials)===JSON.stringify(after.materials);
if(!countsEqual||!texEqual||!matEqual)throw Error('Source topology/texture/material mapping not exact after format normalization');
// Some dequantization tools compensate quantized node transforms. Record changes rather than fabricating parity.
const nodesEqual=JSON.stringify(before.nodes)===JSON.stringify(after.nodes);
if (!nodesEqual) throw Error('Node local transforms changed');
const output=process.argv[3];
await io.write(output,d);
const roundtrip=await io.read(output);const check=summary(roundtrip);
if(JSON.stringify(after.meshes)!==JSON.stringify(check.meshes)||JSON.stringify(after.textures)!==JSON.stringify(check.textures)||JSON.stringify(after.materials)!==JSON.stringify(check.materials))throw Error('GLB round-trip changed source topology or texture mapping');
const bytes=fs.readFileSync(output);const len=bytes.readUInt32LE(12);const j=JSON.parse(bytes.subarray(20,20+len));
const required=j.extensionsRequired||[];if(required.some(e=>['EXT_meshopt_compression','KHR_mesh_quantization','KHR_texture_basisu'].includes(e)))throw Error('Required compressed extension remains');
const tris=after.meshes.flatMap(m=>m.primitives).reduce((n,p)=>n+(p.mode===4?(p.indices??p.vertices)/3:0),0);
const report={source:process.argv[4],required_extensions:required,decoded_triangles:tris,mesh_count:after.meshes.length,node_count:after.nodes.length,material_count:after.materials.length,texture_count:after.textures.length,topology_counts_exact:countsEqual,texture_image_bytes_exact:texEqual,material_texture_names_exact:matEqual,node_local_transform_exact:nodesEqual,output_sha256:crypto.createHash('sha256').update(bytes).digest('hex'),output_bytes:bytes.length};
if(tris!==Number(process.argv[5])) throw Error('Source unique-mesh triangle count mismatch');
fs.writeFileSync(process.argv[6],JSON.stringify(report,null,2));console.log(report);
