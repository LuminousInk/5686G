"""Dry bunchgrass and a low weed, drawn blade by blade. numpy, Pillow. Two cards side by side; colour and cover."""
import numpy as np, sys
from PIL import Image, ImageDraw, ImageFilter
S=4; N=1024
rng=np.random.default_rng(12)
def lin(c): return tuple(int(255*max(0,min(1,v))**(1/2.2)) for v in c)
def blade(d,base,ang,length,width,col,bend,tip):
    pts=[]; x,y=base; a=ang; n=14
    for i in range(n+1):
        t=i/n; pts.append((x,y,width*(1-t)**.7)); a+=bend/n*(1+1.5*t); x+=np.sin(a)*length/n; y-=np.cos(a)*length/n
    for i in range(n):
        x0,y0,w0=pts[i]; x1,y1,w1=pts[i+1]; k=.55+.55*(i/n); dx,dy=x1-x0,y1-y0; l=max(1e-3,np.hypot(dx,dy)); nx,ny=-dy/l,dx/l
        c=[v*k for v in (np.array(col)*(1-i/n*.5)+np.array(tip)*(i/n*.5))]
        d.polygon([(x0-nx*w0,y0-ny*w0),(x0,y0),(x1,y1),(x1-nx*w1,y1-ny*w1)],fill=lin([v*.82 for v in c])+(255,))
        d.polygon([(x0,y0),(x0+nx*w0,y0+ny*w0),(x1+nx*w1,y1+ny*w1),(x1,y1)],fill=lin([v*1.12 for v in c])+(255,))
    return pts[-1]
def card(kind):
    im=Image.new('RGBA',(N*S//2,N*S//2),(0,0,0,0)); d=ImageDraw.Draw(im); M=N*S//2
    cols=[(.36,.27,.13),(.42,.33,.17),(.28,.22,.11),(.24,.23,.10),(.47,.39,.23),(.20,.15,.08)]
    if kind==0:
        for i in range(330):
            t=i/330; c=cols[rng.integers(len(cols))]; sh=.45+.65*t
            a=rng.normal(0,.42); L=M*rng.uniform(.35,.93)*(1-.28*abs(a))
            e=blade(d,(M*.5+rng.normal(0,M*.055),M*1.0),a,L,rng.uniform(3.0,6.5)*M/2048,[v*sh for v in c],rng.normal(0,.55)+a*.5,(.50,.42,.26))
            if t>.5 and rng.random()<.25:
                for k in range(9):
                    r=rng.uniform(4,8)*M/2048; x=e[0]+rng.normal(0,10)*M/2048; y=e[1]+rng.uniform(-8,40)*M/2048; d.ellipse([x-r*.6,y-r*1.7,x+r*.6,y+r*1.7],fill=lin([v*rng.uniform(.8,1.15) for v in (.44,.36,.21)])+(255,))
    else:
        def stem(x,y,a,L,w,depth,sh):
            n=10; 
            for i in range(n):
                a+=rng.normal(0,.10); x1=x+np.sin(a)*L/n; y1=y-np.cos(a)*L/n
                d.line([x,y,x1,y1],fill=lin([v*sh for v in (.19,.14,.09)])+(255,),width=max(1,int(w*(1-.6*i/n))))
                x,y=x1,y1
                if depth and rng.random()<.5: stem(x,y,a+rng.choice([-1,1])*rng.uniform(.4,1.0),L*.55,w*.6,depth-1,sh)
                if depth<2:
                    for _ in range(3):
                        b=a+rng.choice([-1,1])*rng.uniform(.3,1.5); l=M*rng.uniform(.010,.026); g=rng.uniform(.6,1.15)*sh
                        cx,cy=x+np.sin(b)*l*.6,y-np.cos(b)*l*.6; u=(np.sin(b),-np.cos(b)); v=(-u[1],u[0]); q=.34
                        d.polygon([(cx-u[0]*l*.6,cy-u[1]*l*.6),(cx+v[0]*l*q,cy+v[1]*l*q),(cx+u[0]*l*.7,cy+u[1]*l*.7),(cx-v[0]*l*q,cy-v[1]*l*q)],fill=lin([k*g for k in [(.17,.185,.085),(.23,.215,.11),(.30,.25,.13)][rng.integers(3)]])+(255,))
        for i in range(15):
            sh=.5+.6*i/15; a=rng.normal(0,.55); stem(M*.5+rng.normal(0,M*.03),M,a,M*rng.uniform(.34,.58)*(1-.18*abs(a)),11*M/2048,2,sh)
    return im
out=Image.new('RGBA',(N,N//2))
for k in (0,1):
    im=np.array(card(k)).astype(np.float32)
    a=im[...,3:]/255; h=im.shape[0]//(N//2)
    pre=(im[...,:3]*a).reshape(N//2,h,N//2,h,3).mean((1,3)); al=a.reshape(N//2,h,N//2,h,1).mean((1,3))
    rgb=pre/np.maximum(al,1e-3)
    # bleed colour outwards so mipmaps keep no dark rim
    b=Image.fromarray(np.clip(rgb,0,255).astype('uint8')); w=al.copy(); acc=rgb*al
    for s in (2,6,18,50):
        f=lambda z: np.array(Image.fromarray(z.astype('float32'),'F').filter(ImageFilter.GaussianBlur(s)) ) if False else z
    from scipy.ndimage import gaussian_filter as g
    fill=np.zeros_like(rgb); ww=np.zeros_like(al)
    for s in (1,3,9,30):
        q=np.stack([g(acc[...,c],s) for c in range(3)],-1); qw=g(al[...,0],s)[...,None]; m=(1-ww)*np.clip(qw*50,0,1); fill+=m*q/np.maximum(qw,1e-5); ww+=m
    rgb=np.where(al>.5,rgb,fill)
    out.paste(Image.fromarray(np.concatenate([np.clip(rgb,0,255),al*255],-1).astype('uint8'),'RGBA'),(k*N//2,0))
out.save(sys.argv[1])
