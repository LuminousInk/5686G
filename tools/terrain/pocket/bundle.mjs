// node bundle.mjs <converted directory> <private site play directory>
// Only the listed render assets and the Three.js licence are distributed.
import {build} from 'esbuild'
import {readFileSync,writeFileSync,copyFileSync,mkdirSync} from 'node:fs'
import {createHash} from 'node:crypto'
import {gunzipSync,gzipSync} from 'node:zlib'
import {dirname,join,resolve} from 'node:path'
import {fileURLToPath} from 'node:url'
import {surfaces} from './landscape.mjs'

const [, ,input,target]=process.argv
if(!input||!target)throw Error('Expected two private asset directories')
const here=dirname(fileURLToPath(import.meta.url))
const dir=resolve(target,'quick')
mkdirSync(dir,{recursive:true})
const files={}
const dests=['land','towns',...surfaces,'atlas','signs']
for(const key of dests){
  const binary=key==='land'||key==='towns'
  const ext=binary?'.bin':'.webp'
  const raw=readFileSync(join(input,key+ext))
  const payload=binary?gunzipSync(raw):raw
  const limit=6500000
  for(let i=0;i<payload.length;i+=limit){
    const view=payload.subarray(i,i+limit)
    const digest=createHash('sha256').update(view).digest('hex')
    const encoded=binary?gzipSync(view,{level:8}):view
    const url=digest.slice(0,24)+ext
    writeFileSync(join(dir,url),encoded)
    const data=files[key]??={image:!binary,size:payload.length,parts:[]}
    data.parts.push({url,sha:digest,bytes:encoded.length,start:i,size:view.length})
  }
}
copyFileSync(resolve(here,'node_modules/three/LICENSE'),join(dir,'Three-LICENSE.txt'))
const script=resolve(dir,'../quick.js')
const roads=readFileSync(resolve(here,'../../../src/world/population/cartway.gdshaderinc'),'utf8')
await build({
  entryPoints:[join(here,'entry.mjs')],bundle:true,format:'esm',target:'es2021',outfile:script,
  minify:true,legalComments:'inline',define:{__FREIGHT_ROADS__:JSON.stringify(roads),__RENDER_ASSETS__:JSON.stringify(files)}
})
const total=Object.values(files).flatMap(x=>x.parts).reduce((sum,p)=>sum+p.bytes,0)
console.log('Packed viewer with 3D assets',total+readFileSync(script).length,'bytes')

copyFileSync(join(here,'motor.mjs'),resolve(target,'motor.js'))
