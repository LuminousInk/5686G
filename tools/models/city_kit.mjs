// Split static, owner-supplied scenes into ground-centred modules. Each module
// is one mesh at identity. Pieces from a source share its materials and images.
import {createHash} from "node:crypto";
import {mkdir, readFile, writeFile} from "node:fs/promises";
import {join, resolve} from "node:path";
import {getBounds, NodeIO, Logger, Verbosity} from "@gltf-transform/core";
import {ALL_EXTENSIONS} from "@gltf-transform/extensions";
import {
  dedup, joinPrimitives, metalRough, prune, simplifyPrimitive, transformPrimitive, weld,
} from "@gltf-transform/functions";
import {MeshoptSimplifier} from "meshoptimizer";

const [planPath, category, destination] = process.argv.slice(2);
const plan=JSON.parse(await readFile(planPath,"utf8"))[category];
if (!plan || !destination || resolve(plan.path)===resolve(destination)) throw Error("Pass plan, category and work directory");
const data=await readFile(plan.path);
if(createHash("sha256").update(data).digest("hex")!==plan.sha) throw Error("Changed source "+category);
const io=new NodeIO().registerExtensions(ALL_EXTENSIONS).setLogger(new Logger(Verbosity.ERROR));
const doc=await io.readBinary(data);
if(category==="scrap-tank") await doc.transform(metalRough());
const root=doc.getRoot();
const materials=root.listMaterials();
const names={
  "texas-state-capitol-1k":"legislature","Collection-nuka-vending-1k":"dispenser",
  "old-wooden-watchtower":"lookout","post-apocalyptic-pobeda":"roadster",
  "container-building":"shelter","lowpoly-building":"drygoods","water-tank":"cistern",
  "scrap-tank":"crawler","monster-car":"hauler","motorcycle":"cycle",
};
const target={
  "post-apocalyptic-building-props":9200,
  "large-buildings":32000,"water-tank":8000,"cartoon-fence":2900,"monster-car":21500,
  "scrap-tank":20600,"motorcycle":12000,"rustborn":35900,"rustorne":35000,
  "lowpoly-building":21000,"container-building":23800,"town":31800,
};

function extractCity(name,centre) {
  const block=name.match(/^B(\d\d)_/);
  if(block) return "municipal_"+block[1];
  const rubble=name.match(/^Rubble_(\d\d)_/);
  if(rubble) return "scree_"+rubble[1];
  if(name.startsWith("Hero_")) return centre[0]<0?"slabs_west":"slabs_east";
  if(name.startsWith("Pole_01_") || name.startsWith("Insulator_0_")) return "junction";
  if(name.startsWith("Fence_West_")) return "wire";
  if(name.startsWith("Fence_South_")) return "railing";
  if(name.startsWith("Cover_01_")) return "separator";
  if(name.startsWith("Awning_")) return "canopy";
  if(/^Drum_(Ring_)?0_/.test(name)) return "barrels";
  if(name.startsWith("Fallen_Corrugated_Panel_0")) return "sheet";
  return "";
}

function catalogue(node) {
  // Skip Sketchfab's presentation, axis and source-scene wrapper nodes.
  const chain=[];
  for(let a=node;a;a=a.getParentNode()) chain.unshift(a.getName());
  const name=chain[3]||node.getName();
  const mat=node.getMesh().listPrimitives()[0].getMaterial()?.getName()||"";
  const bounds=getBounds(node);
  const c=bounds.min.map((v,i)=>(v+bounds.max[i])*.5);
  switch(category) {
    case "city": return extractCity(name,c);
    case "Collection-wasteland-props-1k":
      if(mat==="Sand") return "";
      return ["Signs","Bricks"].includes(mat)?"scrap_tiles":"outfitter";
    case "abandoned-street-lights":
      if (/^pillar_0[1-4]$/.test(name)||name.startsWith("Line")) return "feeder";
      return /^pillar_0[5-8]$/.test(name)?"lamp_"+name.slice(-1):"";
    case "industrial-wasteland-pack":
      if(mat.startsWith("01_") || mat.startsWith("02_")) return "oil_drums";
      if(mat.startsWith("03_")) return "paint_tins";
      if(mat.startsWith("04_")) return "pallets";
      return "skip";
    case "post-apocalyptic-building-props":
      if(mat==="Polysurface6341Mtl") return "transformer";
      if(mat==="Dumpster1Mtl") return "bin";
      if(/^Meshpart[34567]Mtl/.test(mat)) return "cans";
      return "exchange";
    case "large-buildings": {
      const group=name.match(/^Building #(\d) (inner|outer)/);
      return group?"tower_"+group[1]:"";
    }
    case "town":
      // The adobe block is built into a cliff. Exclude the presentation
      // sphere and water planes, retain the rock holding up its balconies.
      return /^(pSphere2|pPlane[234])$/.test(name)?"":"bluff";
    case "rustborn":
      if (name==="polySurface1825") return ""; // A single outlying strand across the original diorama.
      // Retain the supporting strata, approach road and stranded vehicle.
      if (/^T_(Palm|Grass|Vegetation)/.test(mat)) return "";
      if(c[0]<-7.1 || c[0]>14.1 || c[2]<-12.6 || c[2]>9.1 || c[1]>23.) return "";
      return "breaker";
    case "rustorne":
      // The crane and stairs stand on a split mesa. Keep its buttresses
      // and shelves together to avoid a suspended upper floor.
      if (!/^T_(SmallObjects|BigMediumObjects|Bike|RustPlating|FenceStair|WallConcrete|BrokenConcrete|RoofFloor|Supports|Crane|HeistMap|Cliff|Ground|Seam|Rocks|Pebbles|CameraWrench)/.test(mat)) return "";
      return "redoubt";
    case "cartoon-fence":
      return c[2]>0?"corral":c[2]<-6.4?"stockade":c[2]<-4.1?"hoarding":"palisade";
    default: return names[category];
  }
}

function cloneForTransform(original) {
  if(original.listTargets().length) throw Error("Use the static export for "+category);
  const p=original.clone();
  for(const key of p.listSemantics()) {
    const attribute=p.getAttribute(key);
    if(/^JOINTS_|^WEIGHTS_/.test(key)) p.setAttribute(key,null);
    else if(["POSITION","NORMAL","TANGENT"].includes(key)) {
      p.setAttribute(key,attribute.clone().setArray(attribute.getArray().slice()));
    }
  }
  const indices=p.getIndices();
  if(indices) p.setIndices(indices.clone().setArray(indices.getArray().slice()));
  return p;
}

function signature(p) {
  const attrs=p.listSemantics().sort().map(key=>{
    const a=p.getAttribute(key);
    return key+"/"+a.getComponentType()+"/"+a.getType()+"/"+a.getNormalized();
  });
  return [materials.indexOf(p.getMaterial()),p.getMode(),!!p.getIndices(),...attrs].join(":");
}

const groups=new Map();
root.listScenes()[0].traverse(node=>{
  if(!node.getMesh()) return;
  const key=catalogue(node);
  if(!key) return;
  if(!groups.has(key)) groups.set(key,[]);
  groups.get(key).push(node);
});
if(!groups.size) throw Error("No modules selected in "+category);
const inputNodes=root.listNodes();
const inputScenes=root.listScenes();
const outputScene=doc.createScene("City");
root.setDefaultScene(outputScene);
const bounds={};
for(const [key,nodes] of groups) {
  const mesh=doc.createMesh(key);
  const buckets=new Map();
  const bbox=nodes.map(n=>getBounds(n));
  const min=[0,1,2].map(i=>Math.min(...bbox.map(b=>b.min[i])));
  const max=[0,1,2].map(i=>Math.max(...bbox.map(b=>b.max[i])));
  const centre=[(min[0]+max[0])*.5,min[1],(min[2]+max[2])*.5];
  for(const node of nodes) {
    const matrix=node.getWorldMatrix().slice();
    for(let i=0;i<3;i++) matrix[12+i]-=centre[i];
    for(const original of node.getMesh().listPrimitives()) {
      const p=cloneForTransform(original);
      transformPrimitive(p,matrix);
      const id=signature(p);
      if(!buckets.has(id)) buckets.set(id,[]);
      buckets.get(id).push(p);
    }
  }
  for(const prims of buckets.values()){
    const prim=prims.length===1?prims[0]:joinPrimitives(prims);
    mesh.addPrimitive(prim);
    if(prims.length>1) for(const p of prims) p.dispose();
  }
  outputScene.addChild(doc.createNode(key).setMesh(mesh));
  bounds[key]={parts:nodes.length,span:min.map((v,i)=>max[i]-v)};
}
for(const n of inputNodes) n.dispose();
for(const scene of inputScenes) scene.dispose();
for(const animation of root.listAnimations()) animation.dispose();
for(const skin of root.listSkins()) skin.dispose();
await doc.transform(prune(),dedup(),weld());
function faces(mesh) {
  return mesh.listPrimitives().reduce((n,p)=>n+(p.getIndices()||p.getAttribute("POSITION")).getCount()/3,0);
}
const original=root.listMeshes().reduce((n,m)=>n+faces(m),0);
const ratio=((target[category]||Infinity)*groups.size)/original;
if (ratio<.97) {
  await MeshoptSimplifier.ready;
  // The source buildings split many vertices at hard normals and material
  // seams. Include UV and normal variation in the cost of collapsing an edge.
  for (const mesh of root.listMeshes()) for (const prim of mesh.listPrimitives()) {
    const indices=prim.getIndices();
    if (!indices || indices.getCount()<72) continue;
    const simplifier={
      ...MeshoptSimplifier,
      simplify(indices,positions,stride,count,err) {
        const normals=prim.getAttribute("NORMAL")?.getArray();
        const uvs=prim.getAttribute("TEXCOORD_0")?.getArray();
        if(!normals||!uvs) return MeshoptSimplifier.simplify(indices,positions,stride,count,err);
        const n=positions.length/stride;
        const attrs=new Float32Array(n*5);
        for(let i=0;i<n;i++) {
          for(let j=0;j<3;j++) attrs[i*5+j]=normals[3*i+j];
          attrs[5*i+3]=uvs[2*i]; attrs[5*i+4]=uvs[2*i+1];
        }
        return MeshoptSimplifier.simplifyWithAttributes(indices,positions,stride,attrs,5,
          [.013,.013,.013,.12,.12],null,count,err,["Permissive","RegularizeLight"]);
      },
    };
    simplifyPrimitive(prim,{simplifier,ratio:Math.max(ratio,36/indices.getCount()),error:.013});
  }
  await doc.transform(prune(),dedup());
}
for(const node of outputScene.listChildren()){
  const key=node.getName(), box=getBounds(node);
  if(!bounds[key]||!node.getMesh()) throw Error("Missing "+key);
  const dims=box.max.map((v,i)=>v-box.min[i]);
  if(!dims.every(s=>Number.isFinite(s)&&s>.001)) throw Error("Invalid bounds "+key);
  const origin=[-(box.min[0]+box.max[0])*.5,-box.min[1],-(box.min[2]+box.max[2])*.5];
  bounds[key]={...bounds[key],faces:faces(node.getMesh()),dims,origin};
}
if(outputScene.listChildren().length!==groups.size) throw Error("Lost modules for "+category);
// Stable texture names avoid a source URI pointing at a previous import.
root.listTextures().forEach((tex,index)=>tex.setName(category+"_"+index).setURI(""));
await mkdir(destination,{recursive:true});
await io.write(join(destination,"model.glb"),doc);
await writeFile(join(destination,"pieces.json"),JSON.stringify(bounds,null,1)+"\n");
console.log(category,groups.size,"modules",original,"to",Object.values(bounds).reduce((a,v)=>a+v.faces,0));
