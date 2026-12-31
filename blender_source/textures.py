import numpy as np, os, sys
from PIL import Image
OUT=sys.argv[-1]; N=256
rng=np.random.default_rng(4)
def noise(beta, lo=1):
    f=np.fft.fftfreq(N)*N; r=np.sqrt(f[None,:]**2+f[:,None]**2); r[0,0]=1
    a=np.where(r>=lo, r**(-beta), 0); a[0,0]=0
    h=np.fft.ifft2(a*np.exp(2j*np.pi*rng.random((N,N)))).real
    return (h-h.min())/(h.max()-h.min())
def save(n,a): Image.fromarray(np.clip(a*255,0,255).astype(np.uint8)).save(os.path.join(OUT,n+'.png'))
def normal(h,s):
    dx=(np.roll(h,-1,1)-np.roll(h,1,1))*s; dy=(np.roll(h,-1,0)-np.roll(h,1,0))*s
    v=np.dstack([-dx,dy,np.ones_like(h)]); v/=np.linalg.norm(v,axis=2,keepdims=True)
    return v*0.5+0.5
# albedo detail is greyscale around 0.5 so vertex colours keep their hue (shader multiplies by 2)
grain=noise(0.2,20); blot=noise(1.6)
h=grain*0.8+blot*0.2; save('asphalt_d',0.5+(grain-0.5)*0.55+(blot-0.5)*0.18); save('asphalt_n',normal(h,3.0))
y,x=np.mgrid[0:N,0:N]
row=(y//64); gx=((x+(row%2)*64)%128); gy=y%64
joint=((gx<3)|(gy<3)).astype(float)
tone=rng.random((4,4))[row%4,((x+(row%2)*64)//128)%4]
save('paving_d',0.5+(tone-0.5)*0.14+(noise(0.6,6)-0.5)*0.22-joint*0.16)
save('paving_n',normal(1-joint*0.8+noise(0.4,12)*0.25,2.2))
c=noise(1.0,2)*0.6+noise(0.3,18)*0.4; save('concrete_d',0.5+(c-0.5)*0.3); save('concrete_n',normal(c,2.0))
s=np.sin((y+noise(2.0)*90)*2*np.pi*8/N)*0.5+0.5; g=noise(0.1,30)
save('sand_d',0.5+(g-0.5)*0.35+(s-0.5)*0.08); save('sand_n',normal(s*0.7+g*0.5,2.0))
save('water_n',normal(noise(2.0,3)*0.8+noise(1.3,10)*0.2,14.0))
save('noise',noise(1.8,2))
# soft sprite for particles
r=np.sqrt((x-127.5)**2+(y-127.5)**2)/127.5
a=np.clip(1-r,0,1)**1.4*(0.75+0.25*noise(1.5,3))
Image.fromarray(np.dstack([np.full((N,N),255)]*3+[np.clip(a*330,0,255)]).astype(np.uint8),'RGBA').resize((128,128)).save(os.path.join(OUT,'soft.png'))
