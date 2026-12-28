import {frontage} from './facades.mjs'
// Display-referred colour throughout this small renderer, including the fog
// equilibrium at the horizon. All shader inputs are local game assets.
export const common=`
uniform vec3 sun;
uniform vec3 haze;
uniform float dust;
uniform float time;
uniform sampler2D noiseMap;
uniform sampler2D shadowTex;
uniform mat4 sunMatrix;
uniform float hasShadow;
uniform vec4 carPose;
float contact(vec2 p){
  vec2 q=p-carPose.xy;
  vec2 v=vec2(dot(q,vec2(carPose.w,-carPose.z)),dot(q,carPose.zw));
  vec2 pad=max(abs(v)-vec2(.78,1.72),vec2(0.));
  float d=length(pad);
  return mix(.362,1.,smoothstep(.0,.93,d));
}
varying vec3 wp;
float sat(float x){return clamp(x,0.,1.);}
const vec3 gold=vec3(.99,.735,.351);
float hash(vec2 p){vec3 v=fract(p.xyx*vec3(.1031,.11369,.13787));v+=dot(v,v.yzx+19.19);return fract((v.x+v.y)*v.z);}
float shadow(vec3 point,float bias){
  if(hasShadow<.1)return 1.;
  vec3 q=(sunMatrix*vec4(point,1.)).xyz*.5+.5;
  float edge=max(abs(q.y-.5),abs(q.x-.5));
  if(edge>.5 || q.z>1. || q.z<0.)return 1.;
  vec2 size=1./vec2(textureSize(shadowTex,0));
  float visibility=0.;
  for(int i=-1;i<=1;i+=2)for(int j=-1;j<=1;j+=2){
    float test=texture2D(shadowTex,q.xy+vec2(float(i),float(j))*size*.545).r;
    visibility+=step(q.z-bias,test);
  }
  return mix(.25*visibility,1.,smoothstep(.427,.5,edge));
}
vec3 atmosphere(vec3 color,vec3 world){
  vec3 ray=world-cameraPosition;
  float r=max(.01,length(ray));
  float falloff=exp(-max(0.,cameraPosition.y+world.y-38.)*.00135);
  float g=sat(dot(ray/r,sun));
  vec3 air=mix(haze,gold,dust*.91)+vec3(.195,.137,.062)*pow(g,6.);
  float a=(.00101*falloff+.000105+.017*dust)*r;
  float m=1.-exp(-a*(.865+.28*sat(a)));
  float glow=.83+.17*smoothstep(-.27,.21,ray.y/r);
  vec3 lit=mix(color,color*vec3(1.07,.90,.67),dust*.82);
  return mix(lit,air*glow,mix(m,1.,smoothstep(1640.,2480.,r)));
}
float cloudShade(vec2 pos){
  vec2 c=pos*.00074+vec2(.08+.00085*time,.43);
  return mix(.86,1.045,smoothstep(.24,.72,texture2D(noiseMap,c).r));
}
vec3 light(vec3 c,vec3 n,float visibility,float occlusion){
  float direct=max(dot(n,sun),0.);
  vec3 ambient=mix(vec3(.452,.368,.324),vec3(.645,.674,.757),sat(n.y*.47+.55));
  vec3 key=vec3(.855,.708,.564)*visibility*direct*(1.-.66*dust);
  return c*(ambient*occlusion+key);
}
vec4 finish(vec3 c){
  float grain=(hash(gl_FragCoord.xy)-.5)*.014;
  vec3 film=(c-.36)*1.072+.354;
  float lum=dot(film,vec3(.2126,.7152,.0722));
  film=mix(vec3(lum),film,.94);
  film=film/(1.+.39*max(film-.823,vec3(0.)));
  return vec4(max(vec3(.012),film+grain),1.);
}`

export const skyVertex=`
varying vec2 clip;
void main(){clip=position.xy;gl_Position=vec4(position.xy,1.,1.);}
`
export const skyFragment=common+`
varying vec2 clip;
uniform mat4 invVP;
uniform sampler2D skyMap;
void main(){
  vec4 p=invVP*vec4(clip,1.,1.);
  vec3 d=normalize(p.xyz);
  float s=sat(dot(d,sun));
  float h=max(d.y,0.);
  vec2 along=normalize(sun.xz),side=vec2(-along.y,along.x);
  vec2 moved=d.xz+vec2(.115*sin(.017*time),.076*sin(.018*time+.2))*h*(1.-smoothstep(.76,.998,s));
  float altitude=atan(h*length(sun.xz)/sun.y*.94,max(length(moved),.0001));
  float lon=atan(dot(moved,side),dot(moved,along)+.000001);
  vec2 uv=vec2(.6001+lon/6.2831853,(1.-altitude*.63661977)*.992248);
  vec2 dx=fract(dFdx(uv)+.5)-.5,dy=fract(dFdy(uv)+.5)-.5;
  vec3 sky=textureGrad(skyMap,uv,dx,dy).rgb;
  sky=sky*sky/.42;
  float blue=smoothstep(.035,.20,sky.b-sky.r);
  vec3 color=mix(sky*vec3(1.035,1.008,.974),sky*vec3(.482,.805,1.12),blue);
  vec3 high=mix(vec3(.16,.36,.604),vec3(.048,.222,.393),smoothstep(.11,.74,h));
  vec3 bank=sqrt(max(vec3(0.),color))*.975;
  bank/=1.+.52*max(vec3(0.),bank-.847);
  vec3 air=mix(haze,gold,dust*.92);
  vec3 dome=mix(high,bank,mix(.64,1.,smoothstep(.32,.81,sky.r)));
  vec2 xy=d.xz/(h+.205);
  float stream=texture2D(noiseMap,xy*vec2(.107,.51)+vec2(time*.0026,0.)).r;
  float veil=smoothstep(.13,.94,stream);
  dome+=vec3(.048,.061,.065)*veil*smoothstep(.14,.5,h);
  dome=mix(dome,gold*(.72+.38*veil),dust*(1.-.53*h));
  vec3 c=mix(air,dome,smoothstep(.004,.172+.057*veil,h));
  c+=vec3(.23,.161,.099)*(pow(s,6.)+pow(s,90.)+2.*pow(s,700.))*(1.-.75*dust);
  c+=vec3(.98,.874,.663)*smoothstep(.99981,.99996,s)*(1.-.94*dust);
  gl_FragColor=finish(c*mix(.72,1.,smoothstep(-.28,-.003,d.y)));
}
`

export const terrainVertex=`
uniform highp sampler2D heights;
varying vec3 wp;
varying vec3 normalW;
varying float cavity;
float ht(ivec2 p){
  return texelFetch(heights,clamp(p,ivec2(0),textureSize(heights,0)-ivec2(1)),0).r;
}
void main(){
  wp=(instanceMatrix*vec4(position,1.)).xyz;
  ivec2 pt=ivec2(round((wp.xz+vec2(3776.,7168.))*.125));
  float e=ht(pt+ivec2(1,0)),w=ht(pt-ivec2(1,0)),n=ht(pt-ivec2(0,1)),s=ht(pt+ivec2(0,1));
  wp.y=ht(pt);
  normalW=normalize(vec3(w-e,16.,n-s));
  cavity=clamp((wp.y-(w+e+s+n)*.25)*.116,-.22,.09);
  gl_Position=projectionMatrix*viewMatrix*vec4(wp,1.);
}`
export const terrainFragment=common+__FREIGHT_ROADS__+`
varying vec3 normalW;
varying float cavity;
uniform sampler2D gravelMap;
uniform sampler2D sandMap;
uniform sampler2D bankMap;
uniform sampler2D rockMap;
uniform sampler2D gritMap;
uniform sampler2D streetsMap;
uniform sampler2D grassMap;
uniform sampler2D ledgeMap;
uniform sampler2D spallMap;
uniform sampler2D roadMap;
vec3 survey(vec2 p) {
  vec2 a=p,corner=vec2(0.);
  if(p.y<-4680.)a=(a+vec2(3380.,6810.))/vec2(3900.,2130.);
  else if(p.y< -1140.){
    a=(a+vec2(960.,2700.))/vec2(1800.,1560.);corner.y=1024.;
  }else if(p.y>=5950.){
    a=(a+vec2(1970.,-5950.))/vec2(2160.,1800.);corner=vec2(1024.);
  }else{
    a=(a+vec2(1040.,-2420.))/vec2(2160.,1920.);corner.x=1024.;
  }
  float inset=min(min(a.x,a.y),min(1.-a.x,1.-a.y));
  if(inset<=.0)return vec3(0.);
  vec3 packet=textureLod(streetsMap,(a*1017.+corner+3.5)/2048.,0.).rgb;
  return packet*smoothstep(0.,.038,inset);
}
void main(){
  vec2 p=wp.xz;
  vec3 a=texture2D(noiseMap,p*.0026).rgb;
  vec3 b=texture2D(noiseMap,p*.0194+vec2(.34,.21)).rgb;
  vec3 c=texture2D(noiseMap,p*.154).rgb;
  vec2 q=p+1.3*a.rg+.27*b.br;
  vec2 twist=mat2(.829,.559,-.559,.829)*q;
  vec3 sand=texture2D(sandMap,twist*.089).rgb;
  vec3 gravel=texture2D(gravelMap,p*.257).rgb;
  vec3 clay=texture2D(bankMap,q*.126).rgb;
  vec3 loose=texture2D(gritMap,twist*.249).rgb;
  vec3 steep=texture2D(rockMap,vec2(p.x*.13+p.y*.109,wp.y*.23+p.y*.036)).rgb;
  vec3 n=normalize(normalW);
  float slope=smoothstep(.023,.216,1.-n.y+cavity*.08);
  float broken=smoothstep(.34,.72,.16*c.r+.39*a.b+.44*b.r);
  float breakline=smoothstep(.36,.71,.64*a.r+.36*b.b);
  float mineral=smoothstep(.44,.78,.58*b.r+.24*c.b+.18*a.g);
  vec3 tint=mix(vec3(1.08,1.115,1.155),vec3(1.26,1.04,.925),breakline);
  float chalk=smoothstep(2600.,3710.,-p.y)*(1.-smoothstep(4740.,5490.,-p.y));
  float metro=smoothstep(5020.,5700.,-p.y);
  float cedar=smoothstep(4450.,4940.,p.y)*(1.-smoothstep(5800.,6630.,p.y));
  tint*=mix(vec3(1.),vec3(.96,1.08,1.26),chalk);
  tint*=mix(vec3(1.),vec3(.715,.84,.996),metro);
  tint*=mix(vec3(1.),vec3(.896,.984,.808),cedar);
  vec3 base=mix(sand*vec3(1.09,1.19,1.31),clay*1.38,broken)*tint;
  vec3 stony=mix(gravel*vec3(.97,1.05,1.19),loose*1.26,breakline);
  vec3 soil=mix(base,stony,.27+.59*mineral);
  vec2 rockUV=abs(n.x)>abs(n.z)?vec2(p.y,wp.y):vec2(p.x,wp.y);
  vec3 ledge=texture2D(ledgeMap,rockUV*vec2(.081,.127)+.039*b.rg).rgb;
  float band=.53*sin(wp.y*1.354+.53*b.r+.139*p.y)+.31*sin(wp.y*4.6+b.r*1.754-p.x*.036);
  float seam=1.-smoothstep(.018,.098,abs(fract(.298*wp.y+.22*a.r+.146*ledge.r)-.5));
  vec3 bed=mix(steep,ledge,.551)*vec3(1.226,1.,.817)*(1.+.163*band-.21*seam);
  soil=mix(soil,bed,slope*.82);
  vec3 dead=texture2D(grassMap,p*.134).rgb;
  float patchiness=smoothstep(.647,.867,.44*a.g+.41*b.g+.346*c.b);
  soil=mix(soil,dead*vec3(.831,.789,.638),patchiness*(.33+.54*cedar)*(1.-slope));
  float pile=smoothstep(.496,.78,.28*mineral+.41*b.g+.28*c.g);
  vec3 scree=texture2D(spallMap,twist*.245).rgb;
  soil=mix(soil,scree*vec3(1.058,.91,.754),pile*(1.-slope)*.47);
  soil*=.638+.253*a.r+.244*b.r+.223*c.r+cavity;
  float r=length(cameraPosition-wp);
  vec3 district=survey(p);
  float vis=1.;
  if(district.r>.068||district.g>.012||district.b>.012){
    vec2 yard=mat2(.972,.235,-.235,.972)*p;
    vec2 slab=yard*vec2(.254,.239)+.023*(c.rg-.5);
    vec2 gap=abs(fract(slab)-.5);
    float joint=smoothstep(.478,.5,max(gap.x,gap.y))*(1.-smoothstep(.06,.23,length(fwidth(slab))));
    float patchColor=hash(floor(slab));
    float erosion=smoothstep(.26,.74,.51*b.b+.34*c.r+.21*a.g);
    vec3 concrete=(vec3(.337,.31,.283)+.143*patchColor)*(.624+.76*gravel.g+.14*c.b)*(1.-.46*joint);
    float lot=smoothstep(.12,.76,district.g);
    soil=mix(soil,concrete,lot*(.82-.48*erosion));
    float rim=5.5-district.r*10.9;
    float rubble=.442*(b.r-.54)+.29*(c.r-.38);
    float road=1.-smoothstep(-.38,.49,rim+rubble);
    vec3 tar=texture2D(roadMap,p*.074).rgb;
    float strip=1.-smoothstep(.061,.24,abs(rim+5.05));
    float gouge=smoothstep(.526,.773,.43*erosion+.212*b.g+.286*gravel.r+.13*c.r);
    float stain=1.-smoothstep(.26,.81,abs(rim+2.18));
    float gutter=1.-smoothstep(.02,.36,abs(rim-.07));
    float apron=1.-smoothstep(.12,1.68,abs(rim-.54));
    vec3 worn=mix(tar*vec3(.857,.878,.973),concrete,.18+.28*erosion)*(.784+.32*b.r+.15*c.r);
    worn=mix(worn,vec3(.717,.505,.21),strip*(1.-erosion)*.39);
    worn*=1.-.136*stain;
    soil=mix(soil,concrete*.89,apron*.76);
    soil=mix(soil,worn,road*(.982-.67*gouge));
    soil*=1.-.325*gutter*(1.-erosion);
    vis=1.-district.b*.89*smoothstep(28.,72.,r);
  }
  vec3 accessLine=freight_access(p);
  if(accessLine.x<accessLine.z+1.4){
    float d=accessLine.x;
    float run=accessLine.y;
    float margin=d+2.1*(c.g-.5)+.52*(a.b-.5);
    float coverage=(1.-smoothstep(.38,1.06,margin/accessLine.z))*(1.-smoothstep(260.,610.,r));
    float press=smoothstep(.1,.69,.47*b.r+.46*c.b+.11*gravel.g);
    float groove=1.-smoothstep(.055,.382,abs(d-.997+.157*(b.b-.5)));
    float block=1.-smoothstep(.24,.43,abs(fract(5.473*run+.71*abs(d-.917))-.5));
    vec3 track=mix(gravel*vec3(.931,.817,.714),loose*vec3(1.06,.882,.69),press*.69);
    track*=.64+.22*b.r+.38*c.b;
    track*=1.-groove*(.213+.13*press+.11*block*(1.-smoothstep(9.,34.,r)));
    if(p.y< -6100.)track*=vec3(.69,.732,.717);
    soil=mix(soil,track,.89*coverage);
  }
  float bump=dot(soil,vec3(.45,.36,.19));
  n=normalize(n+vec3(dFdx(bump),0.,dFdy(bump))*.875*(1.-smoothstep(12.,56.,r)));
  float lightTerm=min(vis,shadow(wp,.00056))*cloudShade(p);
  vec3 lit=light(soil,n,lightTerm,1.+cavity)*contact(p)*(.842+.158*vis);
  gl_FragColor=finish(atmosphere(lit,wp));
}`

export const roadVertex=`
attribute vec3 station;
varying vec3 lane;
varying vec3 wp;
void main(){
 wp=position;
 lane=station;
 gl_Position=projectionMatrix*viewMatrix*vec4(wp,1.);
}`
export const roadFragment=common+`
uniform sampler2D roadMap;
uniform sampler2D tarMap;
uniform sampler2D gravelMap;
varying vec3 lane;
float stripe(float dist,float radius,float aa){return 1.-smoothstep(radius-aa,radius+aa,abs(dist));}
void main(){
  float r=length(cameraPosition-wp);
  vec2 q=wp.xz;
  float lateral=abs(lane.x);
  bool circuit=lane.z<0.;
  float halfWidth=abs(lane.z);
  float edge=lateral-halfWidth;
  vec3 large=texture2D(noiseMap,q*.013).rgb;
  vec3 small=texture2D(noiseMap,q*.232).rgb;
  vec3 asphalt=texture2D(roadMap,q*.067+vec2(.13,.14)).rgb;
  vec3 tar=texture2D(tarMap,q*.297).rgb;
  vec3 pebble=texture2D(gravelMap,q*.204).rgb;
  vec2 fine=texture2D(noiseMap,q*.731).rg;
  float chip=smoothstep(.075,.755,.56*large.r+.62*small.b+.63*(fine.x-.53));
  float chunks=smoothstep(.38,.715,(large.b*.6+small.r*.4)*.762+.63*(tar.r-.043));
  float apron=smoothstep(-.92,1.85,edge+1.36*(large.r-.58)+small.r*.61);
  float scatter=smoothstep(.315,.69,(large.g-.19)*.67+small.r*.31+.92*(asphalt.b-asphalt.r));
  vec3 newRoad=mix(tar*vec3(.89,.91,.972)+.029,asphalt*vec3(.828,.814,.823),.76);
  vec3 worn=newRoad*vec3(1.146,1.069,.957)+vec3(.038,.025,.006);
  vec3 road=mix(newRoad,worn,scatter)*(.823+.246*large.r+.17*small.r);
  road=mix(road,pebble*vec3(.916,.955,1.088),chunks*(.161+large.r*.167));
  float lx=lateral+.022*(small.y-.47);
  float spread=min(.345,max(.008,fwidth(lateral)*.57));
  float paired=max(stripe(lx-.155,.064,spread),0.)*.961;
  float dash=lane.z>7.?stripe(lx-3.947,.071,spread)*smoothstep(.06,.23,mod(lane.y,10.))*(1.-smoothstep(3.66,3.8,mod(lane.y,10.))):0.;
  float stripeEdge=stripe(lx-halfWidth+.47,.077,spread);
  float rub=smoothstep(.186,.627,chip*.59+small.b*.39+.33*fine.x-.16);
  float alpha=clamp((.35+rub*.65)*(.56+.56*scatter)*.081/max(spread,.081),.0,1.);
  float scuff=1.-smoothstep(.19,.789,abs(mod(lx+.09,3.897)-1.935));
  road*=.95+.072*scuff;
  vec3 yellow=vec3(.864,.578,.193)+tar*.24;
  road=mix(road,yellow,circuit?0.:paired*alpha);
  road=mix(road,vec3(.847,.809,.717),max(dash,stripeEdge)*alpha);
  vec3 berm=pebble*vec3(.932,.929,.986)*(.736+.38*large.r+.21*small.r);
  road=mix(road,berm,apron);
  if(circuit){
    float edgeStripe=stripe(lx-5.06,.16,spread);
    float kerb=stripe(lx-5.75,.52,spread);
    float red=step(.5,fract(lane.y/6.));
    vec3 paint=mix(vec3(.83,.77,.677),vec3(.74,.167,.083),red);
    float grip=1.-smoothstep(.18,.77,abs(abs(lx-1.91)-.81));
    road*=.93-.16*grip;
    road=mix(road,vec3(.85,.793,.683),edgeStripe*(.59+.38*rub));
    road=mix(road,paint,kerb*(.61+.36*rub));
    float lap=mod(lane.y+216.,432.)-216.;
    float start=stripe(lap,.81,spread)*(1.-smoothstep(4.7,4.9,lx));
    float square=mod(floor(lane.x*1.85)+floor(lap*1.85+.5),2.);
    road=mix(road,vec3(.082)+vec3(.78,.74,.674)*square,start*(.58+.38*chip));
  }
  // Fractures, tar seams and collapsed edges break up the paving.
  float knot=texture2D(noiseMap,q*.085+small.rg*.041).r;
  float eroded=smoothstep(.546,.728,.41*knot+.271*fine.r+.391*small.g+.21*large.b-.096);
  float joint=abs(knot+.042*fine.y-.53);
  float split=1.-smoothstep(.0015,.015+fwidth(joint)*.22,joint);
  float fracture=(1.-smoothstep(28.,104.,r))*smoothstep(.33,.67,.41*large.b+.59*small.r);
  road=mix(road,pebble*vec3(.693,.666,.646),eroded*(.21+.32*apron));
  road*=1.-.43*split*fracture;
  float luma=dot(road,vec3(.33));
  vec3 n=normalize(cross(dFdx(wp),dFdy(wp)));
  if(n.y<0.)n=-n;
  n=normalize(n+vec3(dFdx(luma),0.,dFdy(luma))*.93);
  vec3 lit=light(road,n,cloudShade(q)*shadow(wp,.00054),1.)*contact(q);
  gl_FragColor=finish(atmosphere(lit,wp));
}`
export const objectVertex=`
attribute vec3 ink;
attribute vec3 tint;
uniform vec4 uvWindow;
uniform int look;
uniform float time;
varying vec3 wp;
varying vec3 shade;
varying vec2 st;
varying vec3 coord;
varying vec3 localWall;
varying vec4 span;
varying vec3 localView;
void main(){
  wp=(instanceMatrix*vec4(position,1.)).xyz;
  coord=position;
  vec3 lengths=vec3(length(instanceMatrix[0].xyz),length(instanceMatrix[1].xyz),length(instanceMatrix[2].xyz));
  span=vec4(lengths*2.,fract(sin(dot(floor(instanceMatrix[3].xz),vec2(15.1,86.4)))*1178.75));
  localWall=(position-vec3(0.,1.,0.))*lengths;
  localView=(cameraPosition-wp)*mat3(instanceMatrix)/max(lengths,vec3(.0001));
  if(look==12||look==13){
    float u=.5+.5*position.x;
    float trail=look==12?.5-.5*position.y:u;
    float wave=time*(look==12?1.17:2.5)+wp.z-7.44*trail;
    wp.x+=sin(wave)*trail*trail*(look==12?.12:.24);
    wp.z+=cos(wave*.85)*trail*(look==12?.11:.14);
    wp.y+=trail*(.062*sin(wave*1.7)-(look==13?.36:.0));
  }
  st=uvWindow.xy+uvWindow.zw*uv;
  shade=ink*tint;
  gl_Position=projectionMatrix*viewMatrix*vec4(wp,1.);
}`
export const objectFragment=common+frontage+`
uniform sampler2D atlasMap;
uniform sampler2D rockMap;
uniform vec4 swatch;
uniform int look;
varying vec3 shade;
varying vec2 st;
varying vec3 coord;
void main(){
  vec3 c=shade;
  vec3 normal=normalize(cross(dFdx(wp),dFdy(wp)));
  vec3 view=normalize(cameraPosition-wp);
  if(dot(normal,view)<0.)normal=-normal;
  vec2 uv=vec2(wp.x*.811+wp.z*.652,wp.y*.916+wp.z*.13-wp.x*.12);
  if(abs(normal.y)>.69)uv=wp.xz;
  vec3 grain=texture2D(noiseMap,uv*.089).rgb;
  if(swatch.z>.0){
    vec2 u=st;
    vec2 dx=dFdx(u)*swatch.z,dy=dFdy(u)*swatch.z;
    vec2 q=fract(u);
    if(u.x>-.0004&&u.x<1.0004)q.x=clamp(u.x,.0,1.);
    if(u.y>-.0004&&u.y<1.0004)q.y=clamp(u.y,.0,1.);
    vec2 clipped=clamp(q,.004,.996)*swatch.z+swatch.xy;
    vec4 tex=textureGrad(atlasMap,clipped,dx,dy);
    if(tex.a<.41)discard;
    c*=tex.rgb;
    if(look!=10)c=mix(c,c*vec3(1.083,.943,.815),.36);
  }
  float base=1.;
  if(look==2||look==3){
    vec2 uv2=uv*vec2(.092,.181)+grain.rg*.09;
    vec3 sand=texture2D(rockMap,uv2).rgb;
    float strata=sin(wp.y*1.86+grain.g*1.36+wp.x*.051+wp.z*.026)*.094;
    float fade=smoothstep(420.,965.,length(wp.xz-vec2(-3040.,-3550.)));
    float limestone=sat(c.g*1.07)*(.45+.55*fade);
    vec3 mineral=mix(vec3(.539,.337,.229),vec3(.54,.424,.324),limestone);
    float crease=1.-smoothstep(.013,.074,abs(fract(.253*(wp.y+.67*grain.r+wp.x*.034-wp.z*.022))-.5));
    float cap=smoothstep(.59,.98,normal.y);
    mineral=mix(mineral,vec3(.629,.497,.367),cap*.49);
    c=mineral*(.53+.52*sat(c.r))*(.49+sand.r*.746+grain.b*.41+strata)*(1.-.25*crease);
    base*=.86+.208*sand.g;
  }
  if(look==4){
    c*=vec3(.895,.838,.729)*(.853+.291*grain.b);
    normal=normalize(mix(normal,vec3(0.,1.,0.),.655));
  }
  if(look==5)c=blockFace(c,normal,view,grain,coord,base);
  if(look==6){
    // Concrete spalling, oxidised metal and roughened timber. Use metres
    // instead of box UVs so a tall wall retains the scale of its aggregate.
    vec3 plaster=texture2D(wallMap,uv*.57).rgb;
    if(abs(normal.y)<.45&&max(span.x,span.z)>1.8&&min(span.x,span.z)<.245){
      vec2 sheet=vec2(abs(coord.x)>abs(coord.z)?localWall.z:localWall.x,localWall.y);
      vec3 corrugated=texture2D(ironMap,sheet*vec2(.38,.409)).rgb;
      plaster=mix(plaster,corrugated,.589);
    }
    float mask=smoothstep(.269,.77,grain.r*.65+plaster.r*.47);
    c*=.585+.636*plaster+.257*grain.r;
    c=mix(c,vec3(.49,.267,.174)*plaster*1.28,(1.-mask)*.17);
    vec3 rim=abs(coord);
    float second=max(min(rim.x,rim.y),min(max(rim.x,rim.y),rim.z));
    c+=.062*smoothstep(.965,.999,second)*grain.g;
    base*=.87+.13*smoothstep(-.99,-.7,coord.y);
  }
  if(look==11){
    float shadowLip=smoothstep(-.95,-.71,coord.y);
    float drip=texture2D(noiseMap,uv*vec2(.39,.061)).g;
    float copper=smoothstep(.01,.133,c.g-c.r);
    c*=mix(vec3(1.098,.97,.914),vec3(.92,1.081,1.032),copper);
    c*=(.81+.295*grain.g)*(1.-.13*smoothstep(.52,.78,drip));
    base*=.69+.31*shadowLip;
  }
  if(look==12){
    vec2 cloth=vec2(.5+.5*coord.x,1.385*(1.-coord.y));
    if(cloth.y>2.71-.139*grain.g+.031*sin(cloth.x*72.))discard;
    c=mix(vec3(.731,.628,.459),vec3(.548,.162,.107),step(.5,cloth.x));
    vec2 emblem=cloth-vec2(.5,.53);
    float angle=atan(emblem.x,-emblem.y);
    float wedge=abs(mod(angle+.62832,1.25664)-.62832);
    float edge=.355*.30902/max(.29,cos(1.25664-wedge));
    if(cloth.y<1.036)c=mix(vec3(.143,.233,.319),vec3(.88,.769,.551),1.-smoothstep(edge-.014,edge,length(emblem)));
    c*=.632+.47*grain.r+.075*sin(cloth.x*21.1+time);
  }
  if(look==13){
    vec2 cloth=.5+.5*vec2(coord.x,-coord.y);
    if(cloth.x>.69+.14*abs(sin(cloth.y*35.))+.32*grain.b)discard;
    float stripe=1.-smoothstep(.044,.061,abs(cloth.y-.68));
    c=mix(vec3(.565,.178,.088),vec3(.741,.586,.357),stripe)*(.51+.75*grain.g);
  }
  if(look==7)c*=1.11;
  if(look==8)c+=vec3(.624,.388,.094);
  if(look==9){
    vec2 current=wp.xz*vec2(.024,.145);
    float ripples=texture2D(noiseMap,current+vec2(.027,.018)*time).r;
    float wind=texture2D(noiseMap,current*.57-vec2(.018,0.)*time).b;
    vec3 n=normalize(vec3(.187*(wind-.47),1.,(ripples-.5)*.366));
    float fresnel=pow(1.-sat(dot(n,view)),3.);
    vec3 surface=mix(vec3(.166,.262,.249),haze*.94,fresnel);
    surface+=vec3(.86,.77,.64)*pow(sat(dot(n,normalize(view+sun))),67.);
    surface*=.79+.392*ripples;
    gl_FragColor=finish(atmosphere(surface*mix(.59,1.,shadow(wp,.001)),wp));
    return;
  }
  vec3 lightDir=normalize(view+sun);
  float bias=.0004+.00062*(1.-sat(dot(normal,sun)));
  float vis=shadow(wp,bias);
  float illum=cloudShade(wp.xz);
  vec3 lit=light(c,normal,vis*illum,base);
  float rimLight=pow(1.-abs(dot(normal,view)),3.);
  lit+=vec3(.99,.866,.739)*pow(sat(dot(lightDir,normal)),24.)*vis*(look==10?.194:.049);
  lit+=vec3(.095,.096,.093)*rimLight*sat(normal.y+.195);
  gl_FragColor=finish(atmosphere(lit,wp));
}`
export const signVertex=`
attribute vec3 ink;
varying vec2 st;
varying vec3 shade;
varying vec3 wp;
void main(){
 wp=position;shade=ink;st=uv;
 gl_Position=projectionMatrix*viewMatrix*vec4(position,1.);
}`
export const signFragment=common+`
uniform sampler2D signsMap;
varying vec2 st;
varying vec3 shade;
void main(){
  vec4 mask=texture2D(signsMap,st);
  if(mask.r<.43||distance(cameraPosition,wp)>243.)discard;
  gl_FragColor=finish(atmosphere(shade*mix(.57,1.,shadow(wp,.001)),wp));
}`
