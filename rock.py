from PIL import Image
import numpy as np
from scipy.ndimage import gaussian_filter
rng=np.random.default_rng(819)
def noise(s):
 v=gaussian_filter(rng.normal(size=(256,256)),s,mode='wrap')
 return v/v.std()
grain=noise(.5)
field=noise(17)+.58*noise(6)+.32*noise(2)+.21*grain
vein=noise(10)+.3*noise(3)+.12*grain
light=9*noise(3)+9*grain+5*noise(1)-19*np.exp(-(vein/.11)**2)
palette=np.array([[35,35,36],[58,57,55],[77,64,53],[98,77,56],[147,121,89],[173,145,110]])
rgb=np.stack([np.interp(field,[-3,-.9,0,.85,1.65,3],v)+light for v in palette.T],-1)
Image.fromarray(np.clip(rgb,18,189).astype('uint8')).save('payload/ue4ss/Mods/CanalProbe/scripts/Rock.png')
