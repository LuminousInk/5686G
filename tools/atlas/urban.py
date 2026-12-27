"""Compile Texas TIGER primary/secondary roads and block-group edges for the four city districts."""
import hashlib
import json
import math
import sys
from pathlib import Path
from urllib.request import urlretrieve

import numpy as np
import shapefile
import shapely as s
from pyproj import Transformer
from scipy.spatial import cKDTree

cache = Path(sys.argv[1])
cache.mkdir(exist_ok=True, parents=True)
root = Path(__file__).resolve().parents[2]
sources = {
    'tx': ('Gabe-Z/WRFViewerApp/865c1264c732b7461fce1217f3392759859411fc/Shapefile/TX/tl_2025_48_prisecroads',
           'c697cb715b167394568aceee4a95ee62f6537ae64509cc4d65457d6fb51bc68c'),
    'bg': ('JustinGOSSES/houston_health_insurance_viz/85b03cc04d55ed399995b6188ecf251cde6af84f/data/cb_2018_48_bg_500k/cb_2018_48_bg_500k',
           'bf85bc723d42ba9ae28ee48d1af6c23dc72b1d6d452326edff649a0bad548114')}
for key, (path, digest) in sources.items():
    target = cache / (key + '.shp')
    if not target.exists():
        urlretrieve('https://raw.githubusercontent.com/'+path+'.shp', target)
    if hashlib.sha256(target.read_bytes()).hexdigest() != digest:
        raise ValueError('Wrong source for '+key)

for group, digest in [('1-100','12415d013da55e44cc15d67d2b279da4cd32a7091cccb07edd241744fede3103'),
                      ('101-200','bf997528f12f32f3107aaf293c5977e1bbdd502b4cf683cac4c3acf40edcc35c')]:
    target = cache / ('ua'+group+'.zip')
    if not target.exists():
        urlretrieve('https://raw.githubusercontent.com/boundaryissues/TIGER2014/'
                    'e6325ba3074e1668c6c4fe4c0d4e65c940e87d16/uac/'+group+'/tl_2014_us_uac10-'+group+'.zip',target)
    if hashlib.sha256(target.read_bytes()).hexdigest()!=digest:
        raise ValueError('Wrong urban areas archive')

projection = Transformer.from_crs(4269,32614,always_xy=True)
# lon / lat, in-game anchor, scale, clockwise map adjustment (radians).
centres = {'dfw':(-96.808,32.779,-993,-6619,29.3,.395),
           'austin':(-97.7404,30.2747,8,3289,17,.17),
           'waco':(-97.123,31.558,-56,-1940,12,.22),
           'antone':(-98.489,29.423,-921,7365,23,.04)}
rects = {'dfw':(-3380,-6810,3900,2130),'austin':(-1040,2420,2160,1920),
         'waco':(-960,-2700,1800,1560),'antone':(-1970,5950,2160,1800)}
# Bomb sites defined separately so real transit corridors can be preserved.
targets = {'dfw':[(-855,-6615,65),(-1440,-6000,118),(-2650,-5540,102),(-2875,-6430,73),
                  (-2200,-6220,84),(-480,-5650,95),(-1710,-5370,70)],
           'waco':[(-320,-1700,62),(300,-2150,81),(415,-1540,53)],
           'antone':[(-1250,7000,88),(-600,6800,67),(-1500,7380,62),(-335,7170,52)],
           'austin':[(-410,3010,81),(390,3500,58),(-270,3740,64),(820,2780,70)]}


def project(name, pts):
    lon,lat,x,y,scale,angle = centres[name]
    a,b = projection.transform(*np.asarray(pts).T)
    ox,oy = projection.transform(lon,lat)
    raw = np.column_stack(((a-ox)*math.cos(angle)-(b-oy)*math.sin(angle),
                            -(a-ox)*math.sin(angle)-(b-oy)*math.cos(angle)))/scale
    # Preserve the central street scale. Compress only outer suburbs that would
    # otherwise extend beyond the corridor. Apply the same warp to each layer.
    left,top,w,h = rects[name]
    ext = np.array([[x-left,y-top],[left+w-x,top+h-y]])-35
    span = np.where(raw<0,ext[0],ext[1])
    knee = span*.52
    u = np.maximum(0,np.abs(raw)-knee)/(span-knee)
    return [x,y]+np.sign(raw)*(np.minimum(np.abs(raw),knee)+(span-knee)*u/(1+u**1.65)**(.49))


def urban_area(name):
    group = '101-200' if name=='waco' else '1-100'
    codes = {'dfw':'22042','antone':'78580','austin':'04384','waco':'91027'}
    db = shapefile.Reader(str(cache/('ua'+group+'.zip')),encoding='latin1')
    i = next(i for i,r in enumerate(db.iterRecords()) if r[0]==codes[name])
    geom = s.transform(s.geometry.shape(db.shape(i).__geo_interface__),lambda pts:project(name,pts))
    return s.make_valid(geom).simplify(5).buffer(11).buffer(-9)


def network(name, src, bounds):
    lon,lat,*_ = centres[name]
    r = 1.35 if name=='dfw' else .7
    x,y,w,h = rects[name]

    bounds = bounds.intersection(s.box(x,y,x+w,y+h))
    lines = []
    db = shapefile.Reader(shp=str(cache/(src+'.shp')))
    for g in db.iterShapes(bbox=[lon-r,lat-r,lon+r,lat+r]):
        projected = project(name,g.points)
        for pts in np.split(projected,g.parts[1:]):
            if len(pts)<2:
                continue
            line = s.LineString(pts).intersection(bounds)
            if not line.is_empty:
                lines.append(line)
    merged = s.line_merge(s.union_all(lines, grid_size=1))
    result = []
    for part in s.get_parts(merged):
        if part.length<(5 if src=='tx' else 24):
            continue
        coords = s.get_coordinates(part.simplify(1.8 if src=='tx' else 3.2)).round().astype(int)
        result.append(coords.flatten().tolist())
    return sorted(result)


def build(name):
    area = urban_area(name)
    major = network(name,'tx',area.buffer(58).simplify(6))
    edges = network(name,'bg',area.simplify(7))
    s.prepare(area)
    x,y,w,h = rects[name]
    rng = np.random.default_rng(1836)
    # Arrange frontages along traced roads. Block-group lines inform local bearings,
    # but a statistical boundary alone is never classified as a highway.
    candidates, samples = [],[]
    for cls,network_lines in enumerate([major, edges]):
        local = []
        for points in network_lines:
            line = s.LineString(np.array(points).reshape(-1,2))
            pts = s.get_coordinates(line.segmentize(3))
            samples.extend(pts)
            for i in np.arange(10,line.length,22 if name=="dfw" else 27):
                c = np.asarray(line.interpolate(i).coords[0])
                tangent = np.asarray(line.interpolate(i+11).coords[0])-line.interpolate(i-10).coords[0]
                angle = math.atan2(tangent[1],tangent[0])
                normal = np.array([-math.sin(angle),math.cos(angle)])
                for sign in [-1,1]:
                    for row in range(3):
                        p = c+normal*sign*((16 if cls else 22)+row*24 if name=="dfw" else (20 if cls else 25)+row*29)
                        local.append([*p,angle,cls+row])
        candidates.extend(local)
    a = np.array(candidates)
    dist = cKDTree(samples).query(a[:,:2])[0]
    major_pts = [s.get_coordinates(s.LineString(np.array(v).reshape(-1,2)).segmentize(3)) for v in major]
    main = cKDTree(np.vstack(major_pts)).query(a[:,:2])[0]
    gap = 19 if name=="dfw" else 22
    a = a[(dist>gap*.32)&(main>gap*.5+4)]
    a = a[s.contains_xy(area,a[:,0],a[:,1])]
    a = a[np.argsort(a[:,3]+rng.random(len(a)))]
    occupied = {}
    sites = []
    for u,v,t,row in a:
        # Local thinning where the compressed map runs out of traversable space.
        clearance = min(u-x,x+w-u,v-y,y+h-v)
        if clearance<rng.uniform(40,260):
            continue
        if not (x+16<u<x+w-16 and y+16<v<y+h-16):
            continue
        col,idx = int((u-x)//28),int((v-y)//28)
        if any((xx-u)**2+(yy-v)**2<gap**2 for i in range(col-1,col+2)
               for j in range(idx-1,idx+2) for xx,yy in occupied.get((i,j),())):
            continue
        if row>=2 and rng.random()<.08:
            continue
        occupied.setdefault((col,idx),[]).append((u,v))
        sites.append([round(u),round(v),round(math.degrees(t))])
    print(name,len(major),len(edges),len(sites))
    return dict(roads=major,edges=edges,sites=sorted(sites),impacts=targets[name])


atlas = {key:build(key) for key in rects}
out = root/'content/zones/city_atlas.json'
with out.open('w') as stream:
    stream.write('{\n')
    for i,(name,city) in enumerate(atlas.items()):
        stream.write((',' if i else '')+'"'+name+'":{\n')
        for j,(key,rows) in enumerate(city.items()):
            stream.write((',' if j else '')+'"'+key+'":[\n')
            stream.write(',\n'.join(json.dumps(row,separators=(',',':')) for row in rows)+']\n')
        stream.write('}\n')
    stream.write('}\n')
