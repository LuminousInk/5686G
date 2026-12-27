"""Illustrate actual generated parcels alongside the game's survey underlay."""
import json,math,sys
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont

out=Path(sys.argv[1])
base=Path(__file__).resolve().parents[1]
def load(path):
    return json.loads(path.read_text())
parcels=load(out/'parcels.json')
atlas=load(base/'content/zones/city_atlas.json')
roads=load(base/'content/zones/i35_corridor.json')
stops=load(base/'src/world/waystops.json')
pois=load(base/'content/zones/sector_index.json')['sectors']
ink='#183332'
red='#ad432d'
paper='#f7e8c0'
teal='#3b797c'
yellow='#eab246'
def font(s,style='NimbusSansNarrow-Bold'):
    return ImageFont.truetype('/usr/share/fonts/opentype/urw-base35/'+style+'.otf',s)
pages=[]
for n,(id,area) in enumerate(parcels.items(),1):
    x,z,w,h=area['area']
    scale=min(2190/w,1500/h)
    sheet=Image.new('RGB',(2400,1980),paper)
    d=ImageDraw.Draw(sheet)
    d.rectangle((25,25,2374,1954),outline=ink,width=7)
    d.rectangle((48,48,2352,198),ink)
    name=dict(dfw='Dallas & Fort Worth',waco='Waco',antone='San Antone',austin='New Austin')[id]
    d.text((92,78),name,font=font(81,'URWBookman-Demi'),fill=paper)
    d.text((2296,106),f'LONE STAR    /    DISTRICT SURVEY     0{n}',font=font(34),fill=yellow,anchor='rm')
    d.text((2296,157),f'{w:,} × {h:,} m     /     {len(area["sites"]):,} parcels     /     70% ruins',font=font(33),fill=paper,anchor='rm')
    tile=Image.new('RGB',(round(w*scale),round(h*scale)),'#dfcf9f')
    pen=ImageDraw.Draw(tile)
    def xy(a,b):
        return round((a-x)*scale),round((b-z)*scale)
    def coord(p):
        return xy(p[0]-960,p[1]+7360)
    for kind,a,b,r,s,angle in area['districts']:
        pts=[]
        c=math.cos(math.radians(angle))
        t=math.sin(math.radians(angle))
        for j in range(100):
            u,v=r*math.cos(j*.06283),s*math.sin(j*.06283)
            pts.append(xy(a+u*c-v*t,b+u*t+v*c))
        pen.polygon(pts,dict(exchange='#c2c79a',bank='#a7c3ae',market='#ecc481',freight='#cea888')[kind])
    for field,width,tint in [('edges',2,'#f7edca'),('roads',5,'#fbf2d9')]:
        for pts in atlas[id][field]:
            pen.line([xy(*pts[i:i+2]) for i in range(0,len(pts),2)],tint,width)
    for a,b,r in atlas[id]['impacts']:
        u,v=xy(a,b)
        for f,col in [(1.13,'#af865d'),(.94,ink),(.83,'#86924d' if id=='dfw' else '#865944'),(.52,'#586543' if id=='dfw' else '#694839')]:
            radius=r*f*scale
            pen.ellipse((u-radius,v-radius,u+radius,v+radius),col)
    for a,b,r,s,angle,ruin,use in area['sites']:
        c,t=math.cos(angle),math.sin(angle)
        poly=[xy(a+i*r*c+j*s*t,b-i*r*t+j*s*c) for i,j in [(-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5)]]
        pen.polygon(poly,red if ruin else ink)
    for key in ['rail_south','rail_north','access','sh130','i35','nw','sw','se','chalk']:
        pts=list(map(coord,roads[key]))
        pen.line(pts,ink,5 if key.startswith('rail') else 12)
        if not key.startswith('rail'):
            pen.line(pts,yellow,7)
    for site in stops:
        u,v=coord((site['x'],site['z']))
        pen.rectangle((u-9,v-9,u+9,v+9),red,paper,3)
    for po in pois:
        u,v=xy(*po['xz'])
        if 0<=u<tile.width and 0<=v<tile.height:
            pen.ellipse((u-12,v-12,u+12,v+12),teal,paper,3)
            label=po['title'].split(' · ')[0]
            pen.text((u-16 if u>tile.width*.65 else u+16,v),label,font=font(27),anchor='rm' if u>tile.width*.65 else 'lm',fill=ink,stroke_width=3,stroke_fill=paper)
    sheet.paste(tile,(1200-tile.width//2,995-tile.height//2))
    for i,(label,color) in enumerate([('Ruin',red),('Standing',ink),('Highway',yellow),('Landmark',teal),('Market district','#ecc481'),('Freight','#cea888'),('Exchange','#c2c79a'),('Banking','#a7c3ae')]):
        l=92+i*272
        d.rectangle((l,1800,l+29,1829),color,ink,2)
        d.text((l+40,1816),label,font=font(32),fill=ink,anchor='lm')
    d.text((92,1895),'Squares with pale outlines mark roadside stops. Street traces include inferred edges. Craters and land use are fictional.',font=font(30),fill=ink,anchor='lm')
    d.text((2292,1895),'MAP UP   /   DALLAS',font=font(30),fill=red,anchor='rm')
    sheet.save(out/(id+'.jpg'),quality=93)
    pages.append(sheet)
pages[0].save(out/'Districts.pdf',resolution=180,quality=94,save_all=True,append_images=pages[1:])
