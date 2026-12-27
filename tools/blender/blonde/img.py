import bpy, numpy as np
def load(p):
    im=bpy.data.images.load(p); im.colorspace_settings.name='Non-Color'; w,h=im.size
    a=np.empty(w*h*4,np.float32); im.pixels.foreach_get(a)
    return a.reshape(h,w,4)[::-1,:,:3].copy()
def save(a,p):
    h,w=a.shape[:2]; im=bpy.data.images.new("o",w,h); im.colorspace_settings.name='Non-Color'
    b=np.ones((h,w,4),np.float32); b[:,:,:3]=np.clip(a,0,1)
    im.pixels.foreach_set(b[::-1].ravel()); im.filepath_raw=p; im.file_format='PNG'; im.save()
