// Convert the real Godot relief, fitted road curves, sky and CC0 surfaces for
// the mobile viewer. The original resources and export stay unchanged.
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs'
import { join } from 'node:path'
import { gzipSync } from 'node:zlib'
import { HDRLoader } from 'three/addons/loaders/HDRLoader.js'
import { FloatType } from 'three'
import { createRequire } from 'node:module'
const sharp = createRequire(import.meta.url)('sharp')
const [source, survey, output] = process.argv.slice(2)
if (!output) throw Error('Pass the game src/world directory, roads.json and a private output directory')
mkdirSync(output, { recursive:true })
const save=(name,bytes)=>writeFileSync(join(output,name),bytes)
const input=readFileSync(join(source,'beds.bin'))
if(input.length!==1024*2048*4)throw Error('Expected the full Texas relief field')
const width=705,height=1921
const field=new Int16Array(width*height)
const buf=Buffer.alloc(width*height*2)
for(let row=0;row<height;row++){
  for(let col=0;col<width;col++){
    const i=row*width+col
    const sample=input.readFloatLE(4*((row+64)*1024+col+128))
    const v=Math.round(32*sample)
    if(!Number.isFinite(v)||Math.abs(v)>=32768)throw Error('Invalid terrain sample')
    field[i]=v
    const d=v-(col?field[i-1]:0)-(row?field[i-width]:0)+(row&&col?field[i-width-1]:0)
    const zig=d<0?-2*d-1:2*d
    if(zig>65535)throw Error('Terrain overflow')
    buf[i]=zig&255
    buf[i+field.length]=zig>>8
  }
}
const {rivers,roads}=JSON.parse(readFileSync(survey,'utf8'))
// The race ribbon uses the normal road shader in Godot. Like other roads,
// it is left out of the mesh archive and drawn here from the live gates.
const circuit=JSON.parse(readFileSync(join(source,'../../content/zones/cota.json'),'utf8'))
const gates=circuit.objects.filter(row=>row.asset_tag==='landmark.race_track')
  .map(row=>[circuit.xz[0]+row.transform.pos[0],circuit.xz[1]+row.transform.pos[2]])
if(gates.length<3)throw Error('The circuit has no complete racing line.')
const gate=i=>gates[(i+gates.length)%gates.length]
// Six Catmull–Rom segments per gate, as in towns/speedway.gd.
roads.cota=[]
for(let i=0;i<gates.length;i++){
  for(let j=0;j<6;j++){
    const t=j/6
    roads.cota.push([0,1].map(k=>{
      const a=gate(i-1)[k],b=gate(i)[k],c=gate(i+1)[k],d=gate(i+2)[k]
      return .5*(2*b+t*((c-a)+t*((2*a-5*b+4*c-d)+t*(3*(b-c)-a+d))))
    }))
  }
}
roads.cota.push(gates[0])
const routes=[]
for(const [id,path] of Object.entries(roads)){
  const data=[]
  let x=0,z=0
  for(const [east,south] of path){
    const a=Math.round(east*32),b=Math.round(south*32)
    data.push(a-x,b-z)
    x=a;z=b
  }
  routes.push([id,data])
}
const head=Buffer.from(JSON.stringify({width,height,x0:-3776,z0:-7168,rivers,routes}))
const index=Buffer.alloc(4)
index.writeUInt32LE(head.length)
save('land.bin',gzipSync(Buffer.concat([index,head,buf]),{level:8}))
const weather=readFileSync(join(source,'sky/sunflowers_puresky_2k.hdr'))
const hdr=new HDRLoader().setDataType(FloatType).parse(weather.buffer.slice(weather.byteOffset,weather.byteOffset+weather.length))
const w=hdr.width,h=hdr.height/2+4
const sky=Buffer.alloc(w*h*3)
for(let i=0;i<w*h;i++){
  for(let j=0;j<3;j++){
    sky[i*3+j]=Math.round(255*Math.min(1,Math.sqrt(Math.max(0,hdr.data[i*4+j])*.42)))
  }
}
save('sky.webp',await sharp(sky,{raw:{width:w,height:h,channels:3}}).webp({quality:94,effort:5}).toBuffer())
for(const [key,file,size,q] of [
 ['rock','rock023_alb_ht.webp',512,85],['gravel','dry_ground_rocks_height.webp',512,88],
 ['grit','dry_riverbed_rock_height.webp',512,81],['sand','rocky_trail_02_height.webp',512,83],
 ['noise','wash.png',256,89],['road','aerial_asphalt_01_height.webp',768,90],
 ['tar','tarred_gravel_height.webp',512,82],['bank','cracked_red_ground_height.webp',512,81],
 ['wall','broken_wall_height.webp',512,86],['brick','factory_brick_height.webp',512,86],
 ['iron','corrugated_iron_03_height.webp',384,83],['ledge','rock_face_03_height.webp',512,88],
 ['grass','withered_grass_height.webp',384,82],['spall','rubble_height.webp',384,82]]){
  const out=await sharp(join(source,'materials',file)).removeAlpha().resize(size,size).webp({quality:q,effort:5}).toBuffer()
  save(key+'.webp',out)
}
