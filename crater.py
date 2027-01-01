import numpy as np
from scipy.ndimage import gaussian_filter as blur
from PIL import Image,ImageDraw
n=1024
rng=np.random.default_rng(781)
y,x=np.mgrid[-1:1:complex(n),-1:1:complex(n)]
def noise(s):
 v=blur(rng.normal(size=x.shape),s)
 return v/v.std()
def sat(v):return np.clip(v,0,1)
fine=noise(.6)
ash=noise(3)
rough=noise(10)
big=noise(30)
r=np.hypot(x,y)
q=r+.04*big+.018*rough+.008*ash+.004*fine
a=np.arctan2(y,x)
rays=np.interp((a+np.pi)*80,np.arange(505),rng.uniform(-1,1,505))
smoke=np.exp(-((q/(.51+.04*rays))**3).clip(0,50))
shadow=sat(.5-y+.4*x+.12*rough)
opacity=sat(smoke*(.58+.4*shadow+.07*rough+.04*ash+.06*fine)+.27*sat((.39-q)*8)*shadow)
opacity=np.maximum(opacity,.96*sat((.40-q-.075*y+.045*x)*8))
mask=Image.new('L',(n,n))
draw=ImageDraw.Draw(mask)
def crack(p,angle,length,width,depth):
 steps=max(4,int(length/13))
 for j in range(steps):
  angle+=rng.uniform(-.28,.28)
  theta=angle+rng.uniform(-.72,.72)
  v=p+np.array([np.cos(theta),np.sin(theta)])*(length/steps)*rng.uniform(.68,1.42)
  w=max(1,round(width*(1-j/steps)**.8))
  draw.line([tuple(p),tuple(v)],int(rng.integers(190,255)),w)
  if depth and j>2 and rng.random()<.19:
   crack(v,angle+rng.choice([-1,1])*rng.uniform(.6,1.25),rng.uniform(37,115),max(2,w*.54),depth-1)
  p=v
for i in range(15):
 angle=(i+rng.random())*2*np.pi/15
 crack(n/2+np.array([np.cos(angle),np.sin(angle)])*110,angle,rng.uniform(195,410),rng.uniform(5,10),2)
lines=np.asarray(mask)/255.
opacity*=1-.55*np.roll(blur(lines,1.7),3,axis=0)
opacity=np.maximum(opacity,lines*.96)
opacity=np.maximum(opacity,blur(lines,5)*.63)*sat((.99-r)*12)
dark=sat(1-opacity)
value=np.clip(9+dark*43+fine*4+ash*6+rough*4-lines*28,3,64)
rgba=np.stack([value,value*.96,value*.93,255*opacity],axis=-1)
Image.fromarray(rgba.astype('uint8')).resize((512,512),Image.Resampling.LANCZOS).save('payload/ue4ss/Mods/CanalProbe/scripts/Crater.png')
