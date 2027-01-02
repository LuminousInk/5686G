# grime: three independent soft noises in one small map
import numpy as np, sys; from PIL import Image
n=512; r=np.random.default_rng(3); f=np.fft.fftfreq(n)*n; y,x=np.meshgrid(f,f,indexing='ij'); rad=np.hypot(x,y)
o=[]
for lo,b in ((2,2.1),(3,1.9),(2,1.7)):
    v=np.fft.ifft2(np.fft.fft2(r.standard_normal((n,n)))*np.where(rad>=lo,1/np.maximum(rad,1)**(b*.5+.5),0)).real
    # even spread, so thresholds in the shader mean shares of the surface
    o.append(np.argsort(np.argsort(v.ravel())).reshape(n,n)/(n*n-1))
Image.fromarray((np.stack(o,-1)*255).astype('uint8')).save(sys.argv[1])
