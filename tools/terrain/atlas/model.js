import * as T from 'three'

// Both surveys use the same grid, colour scale and cartographic overlays.
export function model(data,image){
 const height=new Int16Array(Uint8Array.from(atob(data.elev),c=>c.charCodeAt(0)).buffer)
 const art=document.createElement('canvas');art.width=1250;art.height=3648
 const c=art.getContext('2d')
 c.drawImage(image,0,0,art.width,art.height)
 c.lineCap='round';c.lineJoin='round'
 function path(points,stroke,width,dash=[]){
  c.beginPath();for(let [x,z] of points)c.lineTo((x+3460)*.25,(z+6830)*.25)
  c.strokeStyle=stroke;c.setLineDash(dash);c.lineWidth=width;c.stroke()
 }
 for(let [x,z] of survey.rivers){
  const river=Array.from({length:151},(_,i)=>{let dx=(i-75)*5;return[x+dx,z+42*Math.sin(dx*.014)+7*Math.sin(dx*.039)]})
  path(river,'#927657',10);path(river,'#6394a3',4)
 }
 for(const [name,points] of survey.roads.slice().reverse()){
  const rail=name.includes('rail'), major=name=='i35'
  path(points,'#3a322b',major?10:5)
  path(points,major?'#ffbf56':rail?'#e3dac3':'#a7e1d8',major?5.8:2.7,rail?[7,5]:[])
 }
 const tex=new T.CanvasTexture(art);tex.colorSpace=T.SRGBColorSpace;tex.anisotropy=4
 const geo=new T.PlaneGeometry(5000,14589,313,912).rotateX(-Math.PI/2)
 const V=geo.attributes.position
 for(let i=0;i<V.count;i++) V.setY(i,height[i]/10)
 const chunk=new T.Mesh(geo,new T.MeshBasicMaterial({map:tex,side:T.DoubleSide}))
 const skirt=[],col=[]
 function edge(a,b){
  for(let [k,y] of [[a,1],[b,1],[a,0],[a,0],[b,1],[b,0]]){
   skirt.push(V.getX(k),y?V.getY(k):-140,V.getZ(k))
   col.push(...(y?[.20,.114,.056]:[.014,.015,.014]))
  }
 }
 for(let j=0;j<913;j++)for(let i of [0,313])if(j<912)edge(j*314+i,(j+1)*314+i)
 for(let j of [0,912])for(let i=0;i<313;i++)edge(j*314+i,j*314+i+1)
 const shell=new T.BufferGeometry();shell.setAttribute('position',new T.Float32BufferAttribute(skirt,3));shell.setAttribute('color',new T.Float32BufferAttribute(col,3))
 chunk.add(new T.Mesh(shell,new T.MeshBasicMaterial({vertexColors:true,side:T.DoubleSide})))
 const fullIndex=geo.index, low=[]
 for(let j=0;j<912;j+=3)for(let i=0;i<313;i+=3){
  const a=i+j*314,b=a+942,c=b+Math.min(3,313-i),d=a+Math.min(3,313-i)
  low.push(a,b,d,b,c,d)
 }
 const overview=new T.Uint32BufferAttribute(low,1)
 return {chunk,geo,fullIndex,overview,height}
}
