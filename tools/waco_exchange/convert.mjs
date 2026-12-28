import {NodeIO} from '@gltf-transform/core';
import {ALL_EXTENSIONS} from '@gltf-transform/extensions';
import {dequantize} from '@gltf-transform/functions';
import {MeshoptDecoder} from 'meshoptimizer';
import sharp from 'sharp';
import {createRequire} from 'node:module';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
const require=createRequire(import.meta.url);
const init=require('./basis.cjs');
const sums={'wooden-crate':'fa5b82e8c4f52dd7436fcc3b900ecfd2ce23df1a2b357c5e7fa6fa0b809df554',
 'derelict-railcar':'152268ab2c567776396ceaf72fcbb5cbfb1a1e62b3b22a6b9d6702b4a3f19176'};
const basis=await init();basis.initializeBasis();await MeshoptDecoder.ready;
const io=new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({'meshopt.decoder':MeshoptDecoder});
for(const name of ['wooden-crate','derelict-railcar']){
 const p=process.argv[2]+'/'+name;
 if(createHash('sha256').update(readFileSync(p+'.glb')).digest('hex')!==sums[name])throw Error('Source mismatch');
 const d=await io.read(p+'.glb');
 await d.transform(dequantize());
 for(const t of d.getRoot().listTextures()){
  const f=new basis.KTX2File(t.getImage()),width=f.getWidth(),height=f.getHeight();
  if(!f.startTranscoding())throw Error('decode');
  const data=new Uint8Array(f.getImageTranscodedSizeInBytes(0,0,0,13));
  if(!f.transcodeImage(data,0,0,0,13,0,-1,-1))throw Error('transcode');
  console.log(name,width,height);
  t.setImage(await sharp(data,{raw:{width,height,channels:4}}).png().toBuffer()).setMimeType('image/png');f.close();f.delete();
 }
 for(const e of d.getRoot().listExtensionsUsed())if(['KHR_texture_basisu','EXT_meshopt_compression','KHR_mesh_quantization'].includes(e.extensionName))e.dispose();
 // Align the existing source's bottom centre to the sector resolver origin.
 const scene=d.getRoot().listScenes()[0];
 const offset=name==='wooden-crate'?[.00102778,.00133844,-.00036983]:[-.24474448,-.3666875,-.00013399];
 const anchor=d.createNode('Contact').setTranslation(offset);
 for(const child of scene.listChildren())anchor.addChild(child);
 scene.addChild(anchor);
 await io.write(p+'-native.glb',d);
}
