"""Print the corridor from the game's signed relief grid and survey coordinates."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import numpy as np
import random, json, math, base64, io
from roadbook_icons import vignette

root=Path(__file__).resolve().parents[1]
world=root/'src/world'
zones=root/'content/zones'
def data(path):
    return json.loads(path.read_text())

rng=random.Random(608)
np_rng=np.random.default_rng(608)
plan=data(zones/'i35_corridor.json')
stops=data(world/'waystops.json')
towns=data(zones/'city_atlas.json')
sectors={s['id']:s for s in data(zones/'sector_index.json')['sectors']}
W,H=1000,2918
X,Y=510,315
paper='#f6e6b9'
dark='#1b3737'
red='#aa3a25'
gold='#edac41'
blue='#33777b'
fonts=Path('/usr/share/fonts/opentype/urw-base35')
bold='NimbusSansNarrow-Bold'
book='URWBookman-Demi'
mono='NimbusMonoPS-Bold'
def font(size,f=bold):
    return ImageFont.truetype(str(fonts/(f+'.otf')),size)

def atlas(x,z):
    return round(500+.2*x),round(.2*(z+14190))

def sim(x,z):
    return atlas(x+960,z-7360)

def relief():
    grid=np.fromfile(world/'texas.bin',dtype='<i2').reshape(705,449)
    crop=((7168-2500)/32,(18432-14190)/32,(7168+2500)/32,(18432+399)/32)
    g=Image.fromarray(grid.astype('float32')).resize((W,H),Image.Resampling.BICUBIC,box=crop)
    v=np.array(g)
    y,x=np.mgrid[0:H,0:W].astype('float32')
    def noise(k):
        return np.array(Image.fromarray(np_rng.standard_normal((H//k,W//k)).astype('float32')).resize((W,H),Image.Resampling.BICUBIC))
    a,b,c=noise(83),noise(24),noise(7)
    h=v+a*8+b*3+c*.8
    dz,dx=np.gradient(h)
    shade=np.clip((dx+dz)*11,-55,35)-np.where((h%17)<1.3,15,0)+c*2
    colors=np.array([[150,170,125],[208,192,121],[226,191,116],[207,155,93],[171,113,72],[231,200,124]])
    col=np.stack([np.interp(h,[50,125,200,290,390,620],channel) for channel in colors.T],axis=-1)
    def tint(k,color):
        t=np.clip(k,0,1)[:,:,None]
        col[:]=col*(1-t)+np.array(color)*t
    tint((455-y)/180+a*.24+b*.09,[94,144,88])
    tint((400-x)/260+.2*b+.12*a,[165,143,98])
    tint((x-812)/120+(y-2500)/740+.13*b,[168,94,56])
    tint(1.3-((x-535)/215)**2-((y-2475)/154)**2+.23*b,[151,89,56])
    tint(a*.29+b*.13+c*.05,[78,121,94])
    return Image.fromarray((col+shade[:,:,None]).clip(0,255).astype('uint8'))

im=relief()
d=ImageDraw.Draw(im)
for _ in range(560):
    x,y=rng.randrange(W),rng.randrange(H)
    if x<333 and rng.random()<.4:
        for i in range(rng.randint(2,6)):
            u,v=x+rng.randint(-38,38),y+rng.randint(-26,26)
            k=rng.randrange(9,29)
            d.polygon([(u-k,v),(u-4,v-k*.72),(u+7,v-k*.72),(u+k,v)],'#b5824c')
            d.polygon([(u-2,v-k*.72),(u+6,v-k*.72),(u+k,v),(u+4,v)],'#855e40')
            d.line([(u-k,v),(u-4,v-k*.72),(u+7,v-k*.72)],paper,2)
    else:
        for j in range(rng.randrange(3,16)):
            u,v=x+rng.randint(-29,29),y+rng.randint(-24,24)
            k=rng.randrange(3,9)
            d.line((u,v,u,v+k),dark,2)
            d.ellipse((u-k,v-k,u+k,v+2),rng.choice(['#607555','#617a58','#898d52','#4c6953']),outline='#576748')
            d.arc((u-k+2,v-k+2,u+k,v+3),180,268,'#c5bd75',2)
for t in towns.values():
    for road in t['roads']:
        d.line([sim(*road[j:j+2]) for j in range(0,len(road),2)],'#ede0ac',2)
    for site in t['sites']:
        x,y=sim(*site[:2])
        k=rng.randrange(1,4)
        d.rectangle((x-k,y-1,x+k,y+1),rng.choice(['#825c44','#734e39','#746652','#6b6555']))
    for x,y,r in t['impacts']:
        x,y=sim(x,y)
        r*=.2
        d.ellipse((x-r,y-r,x+r,y+r),'#605338',paper,2)
        d.ellipse((x-r*.68,y-r*.68,x+r*.68,y+r*.68),'#a0bb4e' if y<450 else '#95623f',dark,3)
for z in [-9300,-2370]:
    x=next(x for x,y in plan['i35'] if y==z)
    pts=[atlas(x+t,z+42*math.sin(t*.014)+7*math.sin(t*.039)) for t in range(-440,441,5)]
    d.line(pts,paper,10)
    d.line(pts,blue,6 if z==-9300 else 4)
for key in ['rail_north','rail_south','se','sw','nw','chalk','sh130','access','i35']:
    pts=[atlas(*p) for p in plan[key]]
    rail=key.startswith('rail')
    width=10 if key=='i35' else 7
    d.line(pts,dark,3 if rail else width+2,joint='curve')
    if rail:
        for (x,y),(u,v) in zip(pts,pts[1:]):
            l=max(1,math.hypot(x-u,y-v))
            a,b=(u-x)/l,(v-y)/l
            for t in range(1,int(l),8):
                d.line((x+a*t-4*b,y+b*t+4*a,x+a*t+4*b,y+b*t-4*a),dark,2)
    else:
        d.line(pts,paper,width,joint='curve')
        d.line(pts,red if key=='i35' else blue,width-4,joint='curve')
texture=io.BytesIO()
im.resize((702,2048),Image.Resampling.LANCZOS).save(texture,format='WEBP',quality=91)
asset=world/'roadbook.webp'
if not asset.exists() or asset.read_bytes()!=texture.getvalue():
    asset.write_bytes(texture.getvalue())

# The directory reads clockwise, beginning in San Antone and ending on the Gulf spur.
import sys
out=Path(sys.argv[1] if len(sys.argv)>1 else '.')
out.mkdir(exist_ok=True,parents=True)
index=[
 ('mission','Mission San José','ASHEN ROSE'),('river_walk','River Walk','SAN ANTONE'),('gruene','Gruene Hall','LANDA PARK'),
 ('eden','Vault 25','CANYON DAM'),('cota','Circuit of the Americas','SPEEDWAY'),('capitol','New Austin Capitol','TEXAS RANGERS'),
 ('mart','Super-Duper Mart','ROUND ROCK'),('cavern','Inner Space Cavern','GEORGETOWN'),('wattz','Wattz Mega-Fab','TAYLOR'),
 ('belton','Belton Dam','LEON RIVER'),('boneyard','Brazos Boneyard','TEMPLE'),
 ('waco_bridge','Waco Bridge','BRAZOS CROSSING'),('fort_hood','Fort Hood–Waco','BUNKERS'),
 ('nukees','Nuk-ee’s Plaza','ASPHALT COMANCHES'),('paluxy','Paluxy Canyons','DEATHCLAW COUNTRY'),
 ('comanche_peak','Comanche Peak','NUCLEAR PLANT'),('carswell','Carswell Crater','AIRFIELD'),
 ('stockyards','Fort Worth Stockyards','HALF-LIFE SYNDICATE'),('robco','RobCo Dome','FOUNDRY'),
 ('dealey','Dealey Crater','DALLAS   /   REUNION TOWER'),('poseidon','Poseidon Refinery','SOUTHEAST SPUR')]
assert set(a[0] for a in index)==set(sectors)
guide=Image.new('RGB',(2020,3480),paper)
p=ImageDraw.Draw(guide)
def say(x,y,w,size=32,f=bold,ink=dark):
    p.text((x,y),w,ink,font(size,f),anchor='mm')
for i,c,t in [(0,dark,29),(36,red,5),(46,dark,2)]:
    p.rectangle((i,i,2019-i,3479-i),outline=c,width=t)
p.rectangle((52,52,1968,289),dark)
say(1010,92,'T E X A S     /     D E P A R T M E N T   O F   H I G H W A Y S',26,mono,gold)
say(1014,197,'LONE STAR',141,book,red)
say(1010,191,'LONE STAR',141,book,paper)
for x,words in [(296,['OFFICIAL','MOTOR GUIDE']),(1724,['INTERSTATE','EDITION  35'])]:
    for i,word in enumerate(words):say(x,151+52*i,word,41,bold,paper)
    for y in [109,238]:p.line((x-148,y,x+148,y),gold,4)
guide.paste(im,(X,Y))
p.rectangle((X-4,Y-4,X+W+4,Y+H+4),outline=dark,width=5)
def badge(a,b,i):
    p.ellipse((a-20,b-20,a+20,b+20),dark,paper,3)
    say(a,b+1,str(i),23,bold,paper)
def small(x,y,key):
    color={'rocket':red,'market':gold,'rest':blue,'board':dark}[key]
    if key=='board':
        p.rectangle((x-7,y-6,x+7,y+6),dark,paper,2)
    elif key=='market':
        p.polygon([(x-10,y),(x,y+10),(x+10,y),(x,y-10)],color,dark,2)
    else:
        p.ellipse((x-14,y-14,x+14,y+14),color,paper,2)
        say(x,y+1,'R' if key=='rocket' else '+',19,bold,paper)
positions=[]
for site in stops:
    x,y=atlas(site['x'],site['z'])
    small(x+X,y+Y,site['kind'])
    positions.append([x+X,y+Y,site['kind'],site['caption'],site['route'].upper(),round(site['x']-960),round(site['z']+7360)])
for n,(key,label,slug) in enumerate(index):
    x,y=sim(*sectors[key]['xz'])
    badge(X+x,Y+y,n+1)
    col,row=(276,10-n) if n<=10 else (1744,19-n if n<20 else 9)
    step=262 if n<=10 else 286
    v=Y+row*step
    p.line((col-166,v+2,col+166,v+2),red,2)
    badge(col-175,v+49,n+1)
    vignette(p,col,v+128,key)
    say(col,v+175,label, min(42,int(41*398/max(398,font(41).getlength(label)))))
    say(col,v+216,slug,20,mono,red)
    positions.append([X+x,Y+y,'landmark',label,slug,*sectors[key]['xz'],col,v+122,n+1])
def ribbon(u,v,label,size=40,col=dark):
    x,y=X+u,Y+v
    half=font(size).getlength(label)/2+15
    p.polygon([(x-half-8,y-23),(x+half+8,y-23),(x+half,y),(x+half+8,y+23),(x-half-8,y+23),(x-half,y)],col,paper,2)
    say(x,y+1,label,size,bold,paper)
for a in [(655,55,'DALLAS'),(192,107,'FORT WORTH',34),(530,961,'WACO'),(510,1318,'TEMPLE'),(501,2045,'NEW AUSTIN'),(319,2843,'SAN ANTONE')]:
    ribbon(*a)
for u,v,label in [(800,302,'THE BIG GREEN'),(210,555,'THE SPILLWAY'),(339,1156,'THE RAIL BELT'),(308,2230,'THE GREENHOUSE'),(810,2664,'BRAZOS SCORCH'),(222,2710,'THE MISSIONS')]:
    p.text((X+u,Y+v),label,dark,font(26,book),anchor='mm',stroke_width=3,stroke_fill=paper)
for u,v in [(570,467),(819,1160),(549,1634),(753,2316),(641,2761)]:
    a,b=X+u,Y+v
    p.polygon([(a-22,b-23),(a+22,b-23),(a+22,b+11),(a,b+26),(a-22,b+11)],blue,paper,3)
    p.rectangle((a-18,b-20,a+18,b-10),red)
    say(a,b+4,'35',23,bold,paper)
ribbon(920,1910,'SH 130',27,blue)
a,b=X+98,Y+1531
p.ellipse((a-51,b-51,a+51,b+51),paper,dark,3)
p.polygon([(a-23,b-54),(a+13,b-6),(a+23,b+54),(a-13,b+6)],red,dark,2)
p.text((a-35,b-72),'N',dark,font(30,book),anchor='mm',stroke_width=2,stroke_fill=paper)
p.line((X+51,b+90,X+251,b+90),dark,8)
for i in [0,100,200]:p.line((X+51+i,b+78,X+51+i,b+102),dark,4)
say(X+152,b+125,'1 GAME KM',22,mono)
for i,(key,label) in enumerate([('rocket','Red Rocket'),('market','Trading post'),('rest','Rest area'),('board','Billboard')]):
    x=474+301*i
    small(x,3293,key)
    say(x+119,3293,label,31)
p.rectangle((52,3342,1968,3427),dark)
say(1010,3387,'SAN ANTONE    •    NEW AUSTIN    •    TEMPLE    •    WACO    •    FORT WORTH    •    DALLAS',32,bold,paper)
# Paper grain is seeded so marks do not drift between editions.
noise=np_rng.normal(0,5,(3480,2020)).astype('int16')
art=np.array(guide,dtype='int16')
art+=noise[:,:,None]
guide=Image.fromarray(art.clip(0,255).astype('uint8'))
guide.save(out/'Lone-Star-Guide.jpg',quality=94,subsampling=0)
guide.save(out/'Lone-Star-Guide.pdf',resolution=180,quality=95)
guide.thumbnail((720,1280))
guide.save(out/'proof.jpg',quality=93)

template=Path(__file__).with_name('roadbook.html').read_text()
content=base64.b64encode((out/'Lone-Star-Guide.jpg').read_bytes()).decode()
(out/'Lone-Star-Guide.html').write_text(template.replace('__SITES__',json.dumps(positions)).replace('__ART__',content))
