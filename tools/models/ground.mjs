// Pack Poly Haven's CC0 survey materials for Terrain3D. Source maps stay outside Git.
// node tools/models/ground.mjs CACHE_DIR [OUTPUT_DIR] [--walls]
import {createHash} from "node:crypto";
import {readFile, mkdir, writeFile} from "node:fs/promises";
import {join, resolve} from "node:path";
import {fileURLToPath} from "node:url";
import {promisify} from "node:util";
import {execFile} from "node:child_process";
import sharp from "sharp";

const root = fileURLToPath(new URL("../../src/world/materials/", import.meta.url));
const [cache, exportDir=root] = process.argv.slice(2);
if (!cache || resolve(cache)===resolve(exportDir)) throw Error("Use ground.mjs SOURCE_CACHE [OUTPUT_DIR] [--walls]");
const curl=promisify(execFile);
await mkdir(cache,{recursive:true});
await mkdir(exportDir,{recursive:true});
sharp.concurrency(1);
sharp.cache(false);

async function source(path,url) {
  try {return await readFile(path);}
  catch (e) {if (e.code!=="ENOENT") throw e;}
  if(!/^https:\/\/(api\.polyhaven\.com\/files\/|dl\.polyhaven\.org\/file\/ph-assets\/Textures\/)/.test(url)) throw Error("Unexpected host");
  await curl("curl",["--fail","--silent","--show-error","--max-time","90","--retry","2","--output",path,url]);
  return readFile(path);
}

const list=process.argv.includes("--walls") ? [
  "brick_wall_07","broken_wall","cracked_concrete_wall","damaged_plaster",
  "dirty_concrete","concrete_layers","corrugated_iron_03","factory_brick"
] : ["dry_ground_rocks","mud_cracked_dry_03","dry_river_pebbles","dry_riverbed_rock",
  "rock_face_03","concrete_debris","cracked_concrete_02","aerial_asphalt_01",
  "dirt_aerial_03","rocky_trail_02","rubble","sandstone_cracks"];
for (const id of list) {
  const info=JSON.parse(await source(join(cache,id+".json"),"https://api.polyhaven.com/files/"+id));
  const map=async key=>{
    const meta=info[key]["2k"].jpg;
    const data=await source(join(cache,id+"-"+key+"-2k.jpg"),meta.url);
    if (data.length!==meta.size || createHash("md5").update(data).digest("hex")!==meta.md5) throw Error(id+"/"+key+" download mismatch");
    const {width,height}=await sharp(data).metadata();
    if(width!==2048 || height!==2048) throw Error(id+"/"+key+" wrong size");
    return data;
  };
  for(const [mode,rgb,alpha] of [["height","Diffuse","Displacement"],["normal","nor_gl","Rough"]]){
    const target=join(exportDir,id+"_"+mode+".webp");
    const mask=await sharp(await map(alpha)).extractChannel(0).raw().toBuffer();
    const packed=await sharp(await map(rgb)).joinChannel(mask,
      {raw:{width:2048,height:2048,channels:1}}).webp({quality:mode==="normal"?94:91,alphaQuality:88,effort:4,smartSubsample:true}).toBuffer();
    const meta=await sharp(packed).metadata();
    if(meta.channels!==4) throw Error(id+" does not retain its alpha mask");
    await writeFile(target,packed);
    console.log(id,mode,packed.length);
  }
}
